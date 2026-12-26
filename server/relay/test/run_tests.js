// Run by ../test.sh in this folder.

import { SLEEP_MSEC, World } from "./fake_runtime.js";
import worker, { Gate, Room } from "../src/index.js";
import * as limits from "../src/limits.js";

const MINUTE = 60 * 1000;
let count = 0;
let failures = 0;
let title = "";

function check(isGood, what) {
	count++;
	if (!isGood) {
		failures++;
		print(`FAILED ${title}: ${what}`);
	}
}

function checkEqual(actual, expected, what) {
	const [one, other] = [JSON.stringify(actual), JSON.stringify(expected)];
	check(one === other, `${what}: ${one} instead of ${other}`);
}

function bytes(...values) {
	return new Uint8Array(values).buffer;
}

function newWorld() {
	return new World(worker, { Room, Gate });
}

function create(world, options) {
	const client = world.connect("/create", options);
	client.code = (client.inbox.shift() ?? "").replace("room ", "");
	check(/^[A-HJ-NP-Z2-9]{4}$/.test(client.code), `a proper code: ${client.code}`);
	return client;
}

function meet(world, options) {
	const creator = create(world, options);
	const friend = world.connect(`/join/${creator.code}`, options);
	checkEqual([creator.inbox, friend.inbox], [["ready"], ["ready"]], "both are told");
	creator.inbox = [];
	friend.inbox = [];
	return [creator, friend];
}

function roomOf(world, code) {
	return world.env.ROOMS.objects.get(code);
}

function wrongCode(world, index = 0) {
	return "ABCDEFGH".split("").map((symbol) => symbol.repeat(4)).filter((code) => !roomOf(world, code))[index];
}

function checkNothingLeft(world) {
	for (const [code, room] of world.env.ROOMS.objects) {
		checkEqual(room.getWebSockets().length, 0, `no connection left in ${code}`);
		check(room.storage.isEmpty(), `nothing left in the storage of ${code}`);
	}
	checkEqual(world.env.GATE.writes(), 0, "the gate writes nothing");
	checkEqual(world.openTimers(), 0, "nothing runs any more");
}

function toBytes(text) {
	const size = /^(\d+) bytes$/.exec(text);
	return size ? new Uint8Array(Number(size[1])).buffer : bytes(...text.match(/../g).map((pair) => parseInt(pair, 16)));
}

function toHex(text) {
	const size = /^(\d+) bytes$/.exec(text);
	return size ? "00".repeat(Number(size[1])) : text;
}

function runScenario(lines, isForgetful) {
	const world = newWorld();
	world.isForgetful = isForgetful;
	const clients = {};
	const codes = {};
	const all = [];
	for (const line of lines) {
		if (line.startsWith("wait ")) {
			world.wait(Number(line.slice(5)) * 1000);
			continue;
		}
		const [, name, verb, rest = ""] = /^(\w+) (opens|joins|gets|sends|says|leaves|is closed) ?(.*)$/.exec(line);
		const client = clients[name];
		if (verb === "opens" || verb === "joins") {
			clients[name] = world.connect(verb === "opens" ? rest : `/join/${codes[rest]}`);
			all.push(clients[name]);
		} else if (verb === "gets") {
			const text = client.inbox.shift();
			if (rest === "room *") {
				codes[name] = /^room ([A-HJ-NP-Z2-9]{4})$/.exec(text)?.[1];
				check(codes[name] !== undefined, `${line}: ${text}`);
			} else {
				checkEqual(text, toHex(rest), line);
			}
		} else if (verb === "sends") {
			client.send(toBytes(rest));
		} else if (verb === "says") {
			client.send(rest);
		} else if (verb === "leaves") {
			client.leave();
		} else {
			world.wait(limits.FAREWELL_MSEC);
			checkEqual(client.closeCode, Number(rest), line);
		}
	}
	checkEqual(all.map((client) => client.inbox), all.map(() => []), "no other messages");
	all.forEach((client) => client.leave());
	world.wait(limits.FAREWELL_MSEC);
	checkNothingLeft(world);
}

function loadScenarios() {
	const scenarios = {};
	let current = null;
	for (const line of readFile("scenarios.txt").split("\n")) {
		if (line.startsWith("== ")) {
			current = scenarios[line.slice(3)] = [];
		} else if (line !== "" && !line.startsWith("#")) {
			current.push(line);
		}
	}
	return scenarios;
}

const tests = {
	"what is no player gets a short 404"() {
		const world = newWorld();
		const cases = [
			["/", {}],
			["/anything", {}],
			["/create/", {}],
			["/create/ABCD", {}],
			["/create?x=1", {}],
			["/join", {}],
			["/join/ABCD?x=1", {}],
			["/create", { headers: { Upgrade: null } }],
			["/create", { headers: { Upgrade: "h2c" } }],
			["/create", { method: "POST" }],
			["/create", { headers: { Origin: "https://example.com" } }],
			["/join/ABCD", { headers: { Origin: "null" } }],
		];
		for (const [path, options] of cases) {
			const { status, body, webSocket } = world.request(path, options);
			checkEqual([status, body, webSocket], [404, "Not found\n", null], path);
		}
		world.connect("/create", { headers: { Upgrade: "WebSocket" } });
		checkEqual(world.env.ROOMS.requests() + world.env.GATE.requests(), 2, "only the last one has reached the objects");
	},

	"malformed codes reach no object and do not count"() {
		const world = newWorld();
		for (let index = 0; index < 50; index++) {
			checkEqual(world.connect("/join/ABCDE").inbox, ["refused unknown"], "refused");
		}
		checkEqual(world.env.ROOMS.requests() + world.env.GATE.requests(), 0, "no requests to objects");
		checkEqual(world.connect("/join/ABCD").inbox, ["refused unknown"], "still allowed to try");
	},

	"a wrong code leaves nothing behind"() {
		const world = newWorld();
		const client = world.connect("/join/ABCD");
		checkEqual(world.env.ROOMS.writes(), 0, "nothing written");
		checkEqual(world.openTimers(), 1, "will be closed");
		client.leave();
		checkNothingLeft(world);
	},

	"a room waits for a quarter of an hour"() {
		const world = newWorld();
		const creator = create(world);
		world.wait(limits.WAITING_MSEC - 1);
		checkEqual(creator.closeCode, 0, "still there");
		world.wait(1);
		checkEqual([creator.closeCode, creator.inbox], [1000, []], "closed without a word");
		checkNothingLeft(world);
		checkEqual(world.connect(`/join/${creator.code}`).inbox, ["refused unknown"], "the code is gone");
	},

	"a friend in the last moment"() {
		const world = newWorld();
		const creator = create(world);
		world.wait(limits.WAITING_MSEC - 1);
		const friend = world.connect(`/join/${creator.code}`);
		// The old alarm, if it is on its way already.
		world.watch(roomOf(world, creator.code).instance().alarm());
		world.wait(limits.GAME_MSEC - 1);
		checkEqual([creator.closeCode, friend.closeCode], [0, 0], "they play");
		checkEqual([creator.inbox, friend.inbox], [["ready"], ["ready"]], "both were told once");
		world.wait(1);
		checkEqual([creator.closeCode, friend.closeCode], [1000, 1000], "after six hours it is over");
		checkNothingLeft(world);
	},

	"somebody vanishes without a word"() {
		for (const name of ["error", "close"]) {
			const world = newWorld();
			const [creator, friend] = meet(world);
			creator.vanish(name);
			checkEqual(friend.inbox, ["gone"], "the friend is told");
			world.wait(limits.FAREWELL_MSEC);
			checkEqual(friend.closeCode, 1000, "and sent away");
			checkNothingLeft(world);
		}
	},

	"error and close for the same connection"() {
		const world = newWorld();
		const [creator, friend] = meet(world);
		const room = roomOf(world, creator.code);
		const socket = creator.server;
		creator.vanish();
		world.watch(room.instance().webSocketClose(socket));
		world.pump();
		checkEqual(friend.inbox, ["gone"], "told once");
		check(room.storage.alarm !== null, "the friend will still be sent away");
	},

	"both leave at once"() {
		const world = newWorld();
		const [creator, friend] = meet(world);
		creator.leave();
		friend.leave();
		checkNothingLeft(world);
	},

	"the last words are passed on before the end"() {
		const world = newWorld();
		const [creator, friend] = meet(world);
		creator.push(bytes(1));
		creator.push(bytes(2));
		creator.leave();
		checkEqual(friend.inbox, ["01", "02", "gone"], "in their order");
	},

	"two come at once, one place is free"() {
		const world = newWorld();
		const creator = create(world);
		const pending = [1, 2, 3].map(() => world.requestLater(`/join/${creator.code}`));
		world.pump();
		const texts = pending.map(({ answer }) => answer.webSocket.inbox[0]).sort();
		checkEqual(texts, ["ready", "refused full", "refused full"], "only one gets it");
		checkEqual(creator.inbox, ["ready"], "told once");
	},

	"a taken code is not given again"() {
		// From several addresses, so that only the taken code can be the reason for a refusal.
		const world = newWorld();
		const random = crypto.getRandomValues;
		const values = [[0, 0, 0, 0], [0, 0, 0, 0], [32, 64, 0, 0], [1, 33, 255, 0]];
		crypto.getRandomValues = (array) => (array.length === limits.CODE_LENGTH ? values.shift() : random(array));
		const first = create(world);
		const second = create(world);
		checkEqual([first.code, second.code], ["AAAA", "BB9A"], "codes");
		crypto.getRandomValues = (array) => (array.length === limits.CODE_LENGTH ? [0, 0, 0, 0] : random(array));
		checkEqual(world.connect("/create", { address: "192.0.2.2" }).inbox, ["refused busy"], "no free code found");
		checkEqual([first.inbox, first.closeCode], [[], 0], "the first one is not disturbed");
		// Its connection is only being closed: the code stays taken, so that its end cannot end the next game.
		first.receiveClose = () => {};
		first.send("text");
		checkEqual(world.connect("/create", { address: "192.0.2.3" }).inbox, ["refused busy"], "not yet free");
		checkEqual(world.connect("/join/AAAA").inbox, ["refused unknown"], "but nobody can enter");
		crypto.getRandomValues = random;
	},

	"a game of an hour, forgotten after every event"() {
		const world = newWorld();
		world.isForgetful = true;
		const [creator, friend] = meet(world);
		for (let second = 0; second < 3600; second += 60) {
			creator.send(bytes(second / 60));
			friend.send(bytes(second / 60, 1));
			world.wait(MINUTE);
		}
		checkEqual([creator.inbox.length, friend.inbox.length], [60, 60], "everything has arrived");
		creator.leave();
		world.wait(limits.FAREWELL_MSEC);
		checkNothingLeft(world);
		const room = roomOf(world, creator.code);
		check(room.storage.writes <= 6, `few writes for a game: ${room.storage.writes}`);
		checkEqual([room.requests, world.env.GATE.requests()], [2, 3], "few requests to connect");
	},

	"the pace of the game is allowed"() {
		const world = newWorld();
		const [creator, friend] = meet(world);
		for (let index = 0; index < 20 * 60 * 5; index++) {
			creator.send(bytes(1));
			friend.send(bytes(2));
			world.wait(50);
		}
		checkEqual([creator.closeCode, friend.closeCode], [0, 0], "five minutes without a break");
		// A break of four seconds in the connection, then everything at once.
		world.wait(4000);
		for (let index = 0; index < 80; index++) {
			creator.push(bytes(3));
		}
		world.pump();
		checkEqual(creator.closeCode, 0, "what was held up comes at once");
		checkEqual(friend.inbox.length, 6080, "all of it");
	},

	"too many messages end the game"() {
		const world = newWorld();
		const [creator, friend] = meet(world);
		for (let index = 0; index < limits.MESSAGE_BURST + 1; index++) {
			creator.push(bytes(1));
		}
		world.pump();
		checkEqual(creator.closeCode, 1008, "at once");
		checkEqual([friend.inbox.length, friend.inbox.at(-1)], [limits.MESSAGE_BURST + 1, "gone"], "the friend is told");

		const [, other] = meet(world);
		let seconds = 0;
		while (other.closeCode === 0 && seconds < 60) {
			for (let index = 0; index < 40; index++) {
				other.push(bytes(1));
			}
			world.pump();
			world.wait(1000);
			seconds++;
		}
		checkEqual(other.closeCode, 1008, "40 a second");
		check(seconds >= 8 && seconds <= 15, `after about 12 seconds: ${seconds}`);
	},

	"wrong codes from one source"() {
		const world = newWorld();
		const creator = create(world);
		const code = wrongCode(world);
		for (let index = 0; index < limits.ATTEMPTS_PER_SOURCE; index++) {
			checkEqual(world.connect(`/join/${code}`).inbox, ["refused unknown"], `attempt ${index}`);
		}
		const before = world.env.ROOMS.requests();
		checkEqual(world.connect(`/join/${code}`).inbox, ["refused busy"], "one too many");
		checkEqual(world.connect(`/join/${creator.code}`).inbox, ["refused busy"], "even the right code");
		checkEqual(world.env.ROOMS.requests(), before, "no room was asked");
		check(create(world).closeCode === 0, "but a new game is possible");
		const other = world.connect(`/join/${creator.code}`, { address: "192.0.2.2" });
		checkEqual(other.inbox, ["ready"], "others are not kept out");
		world.wait(limits.WINDOW_MSEC - 1);
		checkEqual(world.connect(`/join/${creator.code}`).inbox, ["refused busy"], "until the window is over");
		world.wait(1);
		checkEqual(world.connect(`/join/${code}`).inbox, ["refused unknown"], "then it goes on");
	},

	"many attempts at the same time"() {
		const world = newWorld();
		const code = wrongCode(world);
		const pending = Array.from({ length: 100 }, () => world.requestLater(`/join/${code}`));
		world.pump();
		const tried = pending.filter(({ answer }) => answer.webSocket.inbox[0] === "refused unknown");
		checkEqual(tried.length, limits.ATTEMPTS_PER_SOURCE, "only the allowed ones get through");
	},

	"right codes do not count"() {
		const world = newWorld();
		for (let index = 0; index < 2 * limits.ATTEMPTS_PER_SOURCE; index++) {
			const creator = create(world, { address: `198.51.100.${index}` });
			checkEqual(world.connect(`/join/${creator.code}`).inbox, ["ready"], `game ${index}`);
		}
	},

	"wrong codes from many sources"() {
		const world = newWorld();
		const code = wrongCode(world);
		let refused = 0;
		for (let index = 0; index < 200; index++) {
			const [text] = world.connect(`/join/${code}`, { address: `198.51.100.${index}` }).inbox;
			refused += text === "refused busy" ? 1 : 0;
		}
		checkEqual(refused, 200 - limits.ATTEMPTS_IN_TOTAL, "limited together");
		world.wait(limits.WINDOW_MSEC);
		checkEqual(world.connect(`/join/${code}`).inbox, ["refused unknown"], "for a short time");
	},

	"rooms from one source and from many"() {
		const world = newWorld();
		for (let index = 0; index < limits.ATTEMPTS_PER_SOURCE; index++) {
			create(world);
		}
		checkEqual(world.connect("/create").inbox, ["refused busy"], "one too many");
		for (let index = 0; index < limits.ATTEMPTS_IN_TOTAL - limits.ATTEMPTS_PER_SOURCE; index++) {
			create(world, { address: `198.51.100.${index}` });
		}
		checkEqual(world.connect("/create", { address: "203.0.113.1" }).inbox, ["refused busy"], "too many of all");
		world.wait(limits.WINDOW_MSEC);
		create(world);
		world.wait(limits.WAITING_MSEC);
		checkNothingLeft(world);
	},

	"who counts as one source"() {
		const same = [
			["2001:db8:1:2:3:4:5:6", "2001:DB8:1:ffff::1"],
			["2001:db8::1", "2001:db8:0:9::1"],
			["192.0.2.1", "192.0.2.1"],
		];
		const different = [
			["2001:db8:1::1", "2001:db8:2::1"],
			["192.0.2.1", "192.0.2.2"],
			["2001:db8::1", "192.0.2.1"],
		];
		for (const [pairs, expected] of [[same, "refused busy"], [different, "refused unknown"]]) {
			for (const [first, second] of pairs) {
				const world = newWorld();
				for (let index = 0; index < limits.ATTEMPTS_PER_SOURCE; index++) {
					world.connect("/join/ABCD", { address: first });
				}
				checkEqual(world.connect("/join/ABCD", { address: second }).inbox, [expected], `${first} and ${second}`);
			}
		}
	},

	"no address goes to a room or stays in the gate"() {
		const world = newWorld();
		const seen = [];
		const get = world.env.ROOMS.get.bind(world.env.ROOMS);
		world.env.ROOMS.get = (id) => ({
			fetch: (request) => {
				seen.push(request);
				return get(id).fetch(request);
			},
		});
		const setEntry = Map.prototype.set;
		const keys = [];
		Map.prototype.set = function (key, value) {
			keys.push(String(key));
			return setEntry.call(this, key, value);
		};
		create(world, { address: "203.0.113.77" });
		create(world, { address: "203.0.113.77" });
		world.wait(limits.WINDOW_MSEC);
		create(world, { address: "203.0.113.77" });
		Map.prototype.set = setEntry;
		checkEqual([...seen[0].headers.values.keys()], ["upgrade"], "headers for the room");
		check(!keys.some((key) => key.includes("203.0.113")), "the gate remembers no address");
		// Others use maps as well: these are the hashes.
		const hashes = keys.filter((key) => /^\d+(,\d+){7}$/.test(key));
		checkEqual(hashes.length, 3, "but a hash");
		checkEqual([hashes[0] === hashes[1], hashes[0] === hashes[2]], [true, false], "another one in every window");
	},

	"nobody gains by letting the gate sleep"() {
		// Everything that is allowed at once, then a pause, for ten minutes. In some of the pauses the gate falls asleep.
		for (const what of ["create", "join/ZZZZ"]) {
			for (const sources of [1, 50]) {
				for (const pause of [1000, 4000, SLEEP_MSEC - 1, SLEEP_MSEC, SLEEP_MSEC + 1000, 2 * SLEEP_MSEC]) {
					const world = newWorld();
					let allowed = 0;
					for (let time = 0; time < 10 * MINUTE; time += pause) {
						for (let index = 0; index < 50; index++) {
							const client = world.connect(`/${what}`, { address: `198.51.100.${index % sources}` });
							allowed += client.inbox[0] === "refused busy" ? 0 : 1;
							client.leave();
						}
						world.wait(pause);
					}
					const title = `${what} from ${sources} with pauses of ${pause}`;
					const most = sources === 1 ? limits.ATTEMPTS_PER_SOURCE : limits.ATTEMPTS_IN_TOTAL;
					const windows = Math.ceil((10 * MINUTE) / limits.WINDOW_MSEC);
					check(allowed <= most * windows, `${title}: ${allowed}, stated are ${most * windows}`);
					check(allowed >= (most * windows) / 3, `${title}: the allowance was used up: ${allowed}`);
					const { starts } = world.env.GATE.all()[0];
					checkEqual(starts > 1, pause >= SLEEP_MSEC, `${title}: the gate was asleep: ${starts}`);
				}
			}
		}
		check(limits.WINDOW_MSEC <= SLEEP_MSEC, "a window is over before the gate can fall asleep");
	},

	"the free plan is used up"() {
		for (const name of ["GATE", "ROOMS"]) {
			const world = newWorld();
			world.env[name].isBroken = true;
			checkEqual(world.connect("/create").inbox, ["refused busy"], `create without ${name}`);
			checkEqual(world.connect("/join/ABCD").inbox, ["refused busy"], `join without ${name}`);
		}
	},

	"no logs, and the settings"() {
		for (const file of ["../src/index.js", "../src/limits.js"]) {
			check(!/console|cloudflare:/.test(readFile(file)), `${file} writes no logs and leaves the import to runtime.js`);
		}
		const config = JSON.parse(readFile("../wrangler.jsonc").replace(/^\s*\/\/.*$/gm, ""));
		checkEqual(config.observability, { enabled: false }, "logs are off");
		checkEqual(config.migrations[0].new_sqlite_classes, ["Room", "Gate"], "classes");
		checkEqual(config.durable_objects.bindings.map((binding) => binding.name), ["ROOMS", "GATE"], "bindings");
	},
};

const scenarios = loadScenarios();
check(Object.keys(scenarios).length === 8, "all scenarios found");
for (const [name, lines] of Object.entries(scenarios)) {
	tests[name] = () => runScenario(lines, false);
	tests[`${name} (forgotten after every event)`] = () => runScenario(lines, true);
}
for (const [name, test] of Object.entries(tests)) {
	title = name;
	try {
		test();
	} catch (error) {
		check(false, `${error}\n${error.stack}`);
	}
}
print(`Tests: ${Object.keys(tests).length}, checks: ${count}, failures: ${failures}`);
if (failures > 0) {
	throw new Error("tests failed");
}
