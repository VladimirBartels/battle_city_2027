// The relay for playing with a friend over the internet, a Cloudflare Worker. It brings two copies of the game together
// by a code and passes messages on. It knows nothing about the game. The protocol is described in docs/ARCHITECTURE.md,
// tools/relay/relay_server.gd is the same relay for one computer.
//
// Nothing here writes a log, and nothing about the players is stored.

import {
	ATTEMPTS_IN_TOTAL,
	ATTEMPTS_PER_SOURCE,
	CODE_ATTEMPTS,
	CODE_LENGTH,
	FAREWELL_MSEC,
	GAME_MSEC,
	MAX_MESSAGE_BYTES,
	MESSAGES_PER_SECOND,
	MESSAGE_BURST,
	SYMBOLS,
	WAITING_MSEC,
	WINDOW_MSEC,
} from "./limits.js";
import { DurableObject } from "./runtime.js";

const CREATE_PATH = "/create";
const JOIN_PATH = "/join/";
const CODE_PATTERN = new RegExp(`^[${SYMBOLS}]{${CODE_LENGTH}}$`);

const CLOSE_NORMAL = 1000;
const CLOSE_NOT_ALLOWED = 1008;
// `readyState` of an open WebSocket.
const OPEN = 1;

// Between the Worker and its objects only.
const DONE = 204;
const UNKNOWN = 404;
const TAKEN = 409;
const TOO_MANY = 429;

export default {
	// The first to see a request. What is no player gets no further than here and costs no request to an object.
	async fetch(request, env, ctx) {
		const url = new URL(request.url);
		const isCreate = url.pathname === CREATE_PATH;
		const isJoin = url.pathname.startsWith(JOIN_PATH);
		const isWebSocket = request.method === "GET" && request.headers.get("Upgrade")?.toLowerCase() === "websocket";
		// Browsers name the page that opens a connection, the game does not. So no page can let its visitors try codes.
		if (!isWebSocket || !(isCreate || isJoin) || url.search !== "" || request.headers.has("Origin")) {
			return new Response("Not found\n", { status: 404 });
		}
		const code = url.pathname.slice(JOIN_PATH.length);
		if (isJoin && !CODE_PATTERN.test(code)) {
			return refuse("unknown", ctx);
		}
		try {
			const source = sourceOf(request.headers.get("CF-Connecting-IP") ?? "");
			return isCreate ? await create(source, env, ctx) : await join(code, source, env, ctx);
		} catch {
			// The objects do not answer, for example because the free plan is used up for today.
			return refuse("busy", ctx);
		}
	},
};

async function create(source, env, ctx) {
	if (!(await askGate("create", source, env))) {
		return refuse("busy", ctx);
	}
	for (let attempt = 0; attempt < CODE_ATTEMPTS; attempt++) {
		const code = newCode();
		const answer = await askRoom("create", code, env);
		if (answer.status !== TAKEN) {
			return answer;
		}
	}
	return refuse("busy", ctx);
}

async function join(code, source, env, ctx) {
	// It counts before it is known whether the code is right: otherwise many attempts at once would all get through.
	if (!(await askGate("join", source, env))) {
		return refuse("busy", ctx);
	}
	const answer = await askRoom("join", code, env);
	if (answer.status === UNKNOWN || answer.status === TAKEN) {
		return refuse(answer.status === UNKNOWN ? "unknown" : "full", ctx);
	}
	// If this fails, the right code goes on counting as a wrong one until the window is over.
	ctx.waitUntil(askGate("joined", source, env).catch(() => {}));
	return answer;
}

async function askGate(what, source, env) {
	const gate = env.GATE.get(env.GATE.idFromName("gate"));
	const answer = await gate.fetch(new Request(`https://gate/${what}`, { method: "POST", body: source }));
	return answer.status === DONE;
}

// The room learns nothing about the player: this is a new request, without the address and the headers of the old one.
function askRoom(what, code, env) {
	const room = env.ROOMS.get(env.ROOMS.idFromName(code));
	return room.fetch(new Request(`https://room/${what}/${code}`, { headers: { Upgrade: "websocket" } }));
}

function newCode() {
	// 256 is a multiple of the number of symbols, so all are equally likely.
	const bytes = crypto.getRandomValues(new Uint8Array(CODE_LENGTH));
	return Array.from(bytes, (byte) => SYMBOLS[byte % SYMBOLS.length]).join("");
}

// Who counts as one: an IPv4 address, or the first 48 bits of an IPv6 address, because one customer may have all
// addresses that begin with them.
function sourceOf(address) {
	if (!address.includes(":")) {
		return address;
	}
	const start = address.split("::")[0].split(":").filter((group) => group !== "");
	return [...start, "0", "0", "0"].slice(0, 3).join(":").toLowerCase();
}

// The game understands only an open connection, so a refusal is one as well, for a moment. The Worker holds it itself:
// a wrong code leaves nothing behind in the room it was meant for.
function refuse(why, ctx) {
	const [client, server] = Object.values(new WebSocketPair());
	server.accept();
	server.send(`refused ${why}`);
	ctx.waitUntil(
		new Promise((resolve) => {
			const end = () => {
				clearTimeout(timer);
				close(server, CLOSE_NORMAL);
				resolve();
			};
			const timer = setTimeout(end, FAREWELL_MSEC);
			server.addEventListener("close", end);
			server.addEventListener("error", end);
		}),
	);
	return new Response(null, { status: 101, webSocket: client });
}

function close(socket, code) {
	try {
		socket.close(code);
	} catch {
		// It is closed already.
	}
}

function say(socket, message) {
	try {
		socket.send(message);
	} catch {
		// It has just been closed. The event for it is on its way and ends the room.
	}
}

// One room, found by its code. It exists as long as its creator is connected, and it ends with the first who leaves.
//
// The object is thrown out of memory whenever nobody has said anything for ten seconds, and is built anew for the next
// event. So it keeps nothing in its fields that matters. What it has to know is attached to the connections:
//   isIn   the player is in the room. Not any more after the end, while the connection is still open
//   until  when the relay closes the connection
// The storage holds nothing but the alarm for the earliest `until`.
export class Room extends DurableObject {
	// How many messages each connection may still send at once. Whoever sends too many keeps the object in memory.
	#allowances = new WeakMap();

	async fetch(request) {
		const [, what, code] = new URL(request.url).pathname.split("/");
		return what === "create" ? this.#create(code) : this.#join();
	}

	async webSocketMessage(socket, message) {
		if (!socket.deserializeAttachment()?.isIn) {
			return;
		}
		const friend = this.#members().find((member) => member !== socket);
		const isGood = message instanceof ArrayBuffer && message.byteLength <= MAX_MESSAGE_BYTES;
		if (isGood && friend !== undefined && this.#maySend(socket)) {
			say(friend, message);
		} else {
			await this.#leave(socket, CLOSE_NOT_ALLOWED);
		}
	}

	async webSocketClose(socket) {
		await this.#leave(socket, CLOSE_NORMAL);
	}

	async webSocketError(socket) {
		await this.#leave(socket, CLOSE_NORMAL);
	}

	// Nobody has come, the game is too long, or somebody has not closed the connection after the end.
	async alarm() {
		const now = Date.now();
		let next = Infinity;
		for (const socket of this.#openSockets()) {
			const { until } = socket.deserializeAttachment();
			if (until > now) {
				next = Math.min(next, until);
			} else {
				socket.serializeAttachment({ isIn: false, until });
				close(socket, CLOSE_NORMAL);
			}
		}
		await (next < Infinity ? this.ctx.storage.setAlarm(next) : this.#cleanUp());
	}

	// From the check to `acceptWebSocket` nothing may wait: otherwise two could get the same place.
	async #create(code) {
		// Also a connection that is only being closed: its end must not end the next game.
		if (this.ctx.getWebSockets().length > 0) {
			return new Response(null, { status: TAKEN });
		}
		const until = Date.now() + WAITING_MSEC;
		const { answer, socket } = this.#accept(until);
		const alarm = this.ctx.storage.setAlarm(until);
		say(socket, `room ${code}`);
		await alarm;
		return answer;
	}

	#join() {
		const count = this.#members().length;
		if (count !== 1) {
			return new Response(null, { status: count === 0 ? UNKNOWN : TAKEN });
		}
		const until = Date.now() + GAME_MSEC;
		const { answer } = this.#accept(until);
		for (const member of this.#members()) {
			member.serializeAttachment({ isIn: true, until });
			say(member, "ready");
		}
		// The alarm for the end of the waiting stays. It then finds the new time.
		return answer;
	}

	#accept(until) {
		const [client, socket] = Object.values(new WebSocketPair());
		this.ctx.acceptWebSocket(socket);
		socket.serializeAttachment({ isIn: true, until });
		return { socket, answer: new Response(null, { status: 101, webSocket: client }) };
	}

	// Also called for somebody who is out already. Then nobody else is in the room.
	async #leave(leaver, code) {
		if (leaver.readyState === OPEN) {
			leaver.serializeAttachment({ isIn: false, until: 0 });
		}
		close(leaver, code);
		const friend = this.#members().find((member) => member !== leaver);
		if (friend !== undefined) {
			const until = Date.now() + FAREWELL_MSEC;
			friend.serializeAttachment({ isIn: false, until });
			say(friend, "gone");
			await this.ctx.storage.setAlarm(until);
		} else if (this.#openSockets().every((socket) => socket === leaver)) {
			await this.#cleanUp();
		}
	}

	#openSockets() {
		return this.ctx.getWebSockets().filter((socket) => socket.readyState === OPEN);
	}

	#members() {
		return this.#openSockets().filter((socket) => socket.deserializeAttachment()?.isIn);
	}

	// Without this an empty database would stay for every code that was ever used.
	async #cleanUp() {
		await this.ctx.storage.deleteAlarm();
		await this.ctx.storage.deleteAll();
	}

	#maySend(socket) {
		const now = Date.now();
		const allowance = this.#allowances.get(socket) ?? { left: MESSAGE_BURST, at: now };
		allowance.left = Math.min(MESSAGE_BURST, allowance.left + ((now - allowance.at) * MESSAGES_PER_SECOND) / 1000);
		allowance.at = now;
		this.#allowances.set(socket, allowance);
		if (allowance.left < 1) {
			return false;
		}
		allowance.left -= 1;
		return true;
	}
}

// There is one gate for the whole relay. It counts attempts and forgets them after a few seconds. It writes nothing into
// the storage and keeps no address: only a hash of it with a random number that changes with every window, so that nobody
// can find out later whom it stood for.
//
// Cloudflare throws the gate out of memory after ten seconds without a request. A window is not longer than that, so
// nothing is lost that still counts. A timer could keep the gate in memory for a longer window, but that time counts for
// the free plan: with a few requests a minute anybody could then use up most of it.
export class Gate extends DurableObject {
	#window = { until: 0 };

	async fetch(request) {
		const what = new URL(request.url).pathname.slice(1);
		const source = await request.text();
		const now = Date.now();
		if (now >= this.#window.until) {
			this.#window = {
				until: now + WINDOW_MSEC,
				salt: crypto.getRandomValues(new Uint8Array(16)).join(),
				total: { create: 0, join: 0 },
				sources: new Map(),
			};
		}
		const { salt, total, sources } = this.#window;
		const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`${salt} ${source}`));
		const key = new Uint8Array(hash).join();
		const own = sources.get(key) ?? { create: 0, join: 0 };
		if (what === "joined") {
			// The code was right, so take the attempt back. In a new window there may be none.
			if (own.join > 0) {
				own.join--;
				total.join--;
			}
			return new Response(null, { status: DONE });
		}
		if (own[what] >= ATTEMPTS_PER_SOURCE || total[what] >= ATTEMPTS_IN_TOTAL) {
			return new Response(null, { status: TOO_MANY });
		}
		own[what]++;
		total[what]++;
		sources.set(key, own);
		return new Response(null, { status: DONE });
	}
}
