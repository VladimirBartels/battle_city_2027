// A small copy of what the relay uses of the Cloudflare runtime, for tests without Node, network and waiting. Time
// stands still unless a test moves it. Written after the documentation of December 2026, strict where that is strict.

let now = 0;
let timers = [];
let nextTimer = 1;
// What is on its way between a client and the relay, in order.
let events = [];

Date.now = () => now;
globalThis.setTimeout = (callback, delay) => {
	timers.push({ id: nextTimer, due: now + delay, callback });
	return nextTimer++;
};
globalThis.clearTimeout = (id) => {
	timers = timers.filter((timer) => timer.id !== id);
};

globalThis.URL = class {
	constructor(text) {
		const [, path, query] = /^[a-z]+:\/\/[^/]+(\/[^?]*)(\?.*)?$/.exec(text);
		this.pathname = path;
		this.search = query ?? "";
	}
};

class FakeHeaders {
	constructor(values = {}) {
		this.values = new Map(Object.entries(values).map(([name, value]) => [name.toLowerCase(), value]));
	}
	get(name) {
		return this.values.get(name.toLowerCase()) ?? null;
	}
	has(name) {
		return this.values.has(name.toLowerCase());
	}
}

globalThis.Request = class {
	constructor(url, { method = "GET", headers = {}, body = "" } = {}) {
		Object.assign(this, { url, method, headers: new FakeHeaders(headers), body });
	}
	async text() {
		return this.body;
	}
};

globalThis.Response = class {
	constructor(body, { status = 200, webSocket = null } = {}) {
		if (body !== null && [101, 204].includes(status)) {
			throw new TypeError("this status has no body");
		}
		Object.assign(this, { body, status, webSocket });
	}
};

globalThis.TextEncoder = class {
	encode(text) {
		return Uint8Array.from(unescape(encodeURIComponent(text)), (symbol) => symbol.charCodeAt(0));
	}
};

globalThis.crypto = {
	getRandomValues(bytes) {
		return bytes.map((_, index) => (bytes[index] = Math.floor(Math.random() * 256)));
	},
	subtle: {
		// Not the real one, but as different for different texts as the tests need it.
		async digest(name, bytes) {
			let [a, b] = [1, 7];
			for (const byte of bytes) {
				a = (Math.imul(a, 16777619) ^ byte) >>> 0;
				b = (Math.imul(b, 31) + byte) >>> 0;
			}
			return new Uint32Array([a, b]).buffer;
		},
	},
};

// Without an event for so long an object is thrown out of memory. The connections stay.
export const SLEEP_MSEC = 10_000;

// What the classes of the relay extend, see ../test.sh.
export class DurableObject {
	constructor(ctx, env) {
		this.ctx = ctx;
		this.env = env;
	}
}

const [IS_OPEN, IS_CLOSING, IS_CLOSED] = [1, 2, 3];

// The end of a connection that the relay holds.
class ServerSocket {
	readyState = IS_OPEN;
	client = null;
	// The room that has accepted it, or null for one that the Worker holds itself.
	room = null;
	listeners = { close: [], error: [], message: [] };
	#attachment = null;
	#hasClosed = false;

	accept() {
		this.isAccepted = true;
	}
	addEventListener(name, listener) {
		this.listeners[name].push(listener);
	}
	send(message) {
		if (this.#hasClosed || this.readyState === IS_CLOSED) {
			throw new TypeError("Can't call WebSocket send() after close().");
		}
		this.client.receive(message);
	}
	close(code) {
		if (!(code >= 1000 && code < 5000) || [1004, 1005, 1006, 1015].includes(code)) {
			throw new TypeError("Invalid WebSocket close code");
		}
		if (this.#hasClosed || this.readyState === IS_CLOSED) {
			return;
		}
		this.#hasClosed = true;
		if (this.readyState === IS_CLOSING) {
			this.readyState = IS_CLOSED;
		} else {
			this.readyState = IS_CLOSING;
			this.client.receiveClose(code);
		}
	}
	serializeAttachment(value) {
		if (this.readyState !== IS_OPEN) {
			throw new Error("attached to a closed connection: it would be lost");
		}
		this.#attachment = JSON.stringify(value);
	}
	// It is lost as soon as either side closes.
	deserializeAttachment() {
		return this.readyState === IS_OPEN && this.#attachment !== null ? JSON.parse(this.#attachment) : null;
	}
}

// The other end: a copy of the game.
class Client {
	// What has arrived and was not looked at yet: texts, binary messages as hex.
	inbox = [];
	closeCode = 0;
	constructor(server) {
		this.server = server;
		server.client = this;
	}
	receive(message) {
		if (this.closeCode === 0) {
			this.inbox.push(typeof message === "string" ? message : toHex(message));
		}
	}
	receiveClose(code) {
		if (this.closeCode === 0) {
			this.closeCode = code;
			// The WebSocket itself answers.
			events.push({ socket: this.server, name: "close", isAnswer: true });
		}
	}
	send(message) {
		if (this.closeCode === 0) {
			events.push({ socket: this.server, name: "message", message });
			pump();
		}
	}
	// For several messages at once.
	push(message) {
		events.push({ socket: this.server, name: "message", message });
	}
	leave() {
		if (this.closeCode === 0) {
			this.closeCode = 1000;
			events.push({ socket: this.server, name: "close" });
			pump();
		}
	}
	// Without a word, like a computer that loses its network.
	vanish(name = "error") {
		this.closeCode = 1006;
		events.push({ socket: this.server, name, isLost: true });
		pump();
	}
}

globalThis.WebSocketPair = class {
	constructor() {
		const server = new ServerSocket();
		this[0] = new Client(server);
		this[1] = server;
	}
};

// The first write makes a database, also for an alarm. Only `deleteAll` takes it away again. Whether that takes the
// alarm as well depends on the compatibility date: here it does not, so that the relay works either way.
class Storage {
	alarm = null;
	hasDatabase = false;
	writes = 0;
	isEmpty() {
		return !this.hasDatabase && this.alarm === null;
	}
	async setAlarm(time) {
		this.writes++;
		this.hasDatabase = true;
		this.alarm = time;
	}
	async deleteAlarm() {
		this.writes++;
		this.hasDatabase = true;
		this.alarm = null;
	}
	async deleteAll() {
		this.hasDatabase = false;
	}
}

// One Durable Object with everything that outlives its instance.
class FakeObject {
	#sockets = [];
	#instance = null;
	#lastEvent = 0;
	storage = new Storage();
	requests = 0;
	// How often it was built anew.
	starts = 0;
	constructor(Class, env) {
		this.Class = Class;
		this.env = env;
	}
	// For an event.
	instance() {
		this.#lastEvent = now;
		if (this.#instance === null) {
			this.#instance = new this.Class(this, this.env);
			this.starts++;
		}
		return this.#instance;
	}
	sleepIfIdle() {
		if (now - this.#lastEvent >= SLEEP_MSEC) {
			this.sleep();
		}
	}
	sleep() {
		this.#instance = null;
	}
	acceptWebSocket(socket) {
		socket.room = this;
		this.#sockets.push(socket);
	}
	getWebSockets() {
		this.#sockets = this.#sockets.filter((socket) => socket.readyState !== IS_CLOSED);
		return [...this.#sockets];
	}
}

class Namespace {
	objects = new Map();
	isBroken = false;
	constructor(Class) {
		if (!(Class.prototype instanceof DurableObject)) {
			throw new TypeError("not a Durable Object");
		}
		this.Class = Class;
	}
	idFromName(name) {
		return { name };
	}
	get({ name }) {
		if (!this.objects.has(name)) {
			this.objects.set(name, new FakeObject(this.Class));
		}
		const object = this.objects.get(name);
		return {
			fetch: async (request) => {
				if (this.isBroken) {
					throw new Error("Exceeded allowed rows written in Durable Objects free tier.");
				}
				object.requests++;
				return object.instance().fetch(request);
			},
		};
	}
	all() {
		return [...this.objects.values()];
	}
	requests() {
		return this.all().reduce((sum, object) => sum + object.requests, 0);
	}
	writes() {
		return this.all().reduce((sum, object) => sum + object.storage.writes, 0);
	}
}

function toHex(buffer) {
	return Array.from(new Uint8Array(buffer), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

let world = null;

function handle({ socket, name, message, isAnswer, isLost }) {
	if (socket.readyState === IS_CLOSED) {
		return;
	}
	if (name !== "message") {
		// When the relay has closed first, or when nobody is there to answer, nothing is left to be done.
		socket.readyState = isAnswer || isLost || socket.readyState === IS_CLOSING ? IS_CLOSED : IS_CLOSING;
	} else if (socket.readyState !== IS_OPEN) {
		return;
	}
	if (socket.room === null) {
		socket.listeners[name].forEach((listener) => listener({ data: message }));
		return;
	}
	const handler = { message: "webSocketMessage", close: "webSocketClose", error: "webSocketError" }[name];
	world.watch(socket.room.instance()[handler](socket, message));
}

// Lets everything happen that does not need any time.
function pump() {
	drainMicrotasks();
	while (events.length > 0) {
		handle(events.shift());
		drainMicrotasks();
		if (world.isForgetful) {
			world.sleep();
		}
	}
	if (world.failure !== null) {
		throw world.failure;
	}
}

// One deployed relay.
export class World {
	failure = null;
	// Throws the objects out of memory after every single event.
	isForgetful = false;
	constructor(worker, { Room, Gate }) {
		world = this;
		[now, timers, events] = [1_800_000_000_000, [], []];
		this.worker = worker;
		this.env = { ROOMS: new Namespace(Room), GATE: new Namespace(Gate) };
	}

	watch(promise) {
		promise.catch((error) => (this.failure = error));
	}

	sleep() {
		this.env.ROOMS.all().forEach((object) => object.sleep());
	}

	// Any request, with the answer of the Worker.
	request(path, { address = "192.0.2.1", headers = {}, method = "GET" } = {}) {
		const pending = this.requestLater(path, { address, headers, method });
		pump();
		return pending.answer;
	}

	// Several of them can be on their way at once, until something else happens.
	requestLater(path, { address = "192.0.2.1", headers = {}, method = "GET" } = {}) {
		const all = { Upgrade: "websocket", "CF-Connecting-IP": address, ...headers };
		for (const name of Object.keys(all)) {
			if (all[name] === null) {
				delete all[name];
			}
		}
		const request = new Request(`https://relay.example${path}`, { method, headers: all });
		const pending = { answer: null };
		const context = { waitUntil: (promise) => this.watch(promise) };
		this.watch(this.worker.fetch(request, this.env, context).then((answer) => (pending.answer = answer)));
		return pending;
	}

	connect(path, options = {}) {
		const { status, webSocket } = this.request(path, options);
		if (status !== 101 || webSocket === null) {
			throw new Error(`no connection for ${path}: ${status}`);
		}
		if (this.isForgetful) {
			this.sleep();
		}
		return webSocket;
	}

	pump() {
		pump();
	}

	// Lets time go by, with every timer and alarm at its own time.
	wait(msec) {
		const end = now + msec;
		for (;;) {
			const alarms = this.env.ROOMS.all()
				.filter((object) => object.storage.alarm !== null)
				.map((object) => ({ due: object.storage.alarm, object }));
			const next = [...timers, ...alarms].sort((one, other) => one.due - other.due)[0];
			if (next === undefined || next.due > end) {
				break;
			}
			this.#goTo(next.due);
			if (next.object === undefined) {
				clearTimeout(next.id);
				next.callback();
			} else {
				next.object.storage.alarm = null;
				this.watch(next.object.instance().alarm());
			}
			pump();
		}
		this.#goTo(end);
	}

	#goTo(time) {
		now = Math.max(now, time);
		for (const namespace of [this.env.ROOMS, this.env.GATE]) {
			namespace.all().forEach((object) => object.sleepIfIdle());
		}
	}

	openTimers() {
		return timers.length;
	}
}
