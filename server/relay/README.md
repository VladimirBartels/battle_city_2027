# Relay for a game with a friend

Two copies of Battle City 2027 on two computers cannot reach each other directly. This small program on the internet brings them together by a code of four characters and passes their messages on. It knows nothing about the game. It is a [Cloudflare Worker](https://developers.cloudflare.com/workers/) with [Durable Objects](https://developers.cloudflare.com/durable-objects/), in plain JavaScript without packages and without a build step.

The protocol is described in `docs/ARCHITECTURE.md`. `tools/relay.sh` starts a relay with the same behavior on one computer.

## How it works
- The Worker (`src/index.js`) answers every request. Only `/create` and `/join/<code>` as a WebSocket get further, everything else gets a 404. Requests that come from a web page in a browser are among "everything else".
- `Room` is one object per code. It holds the two connections and passes messages from one to the other. It sleeps while nobody says anything, and the connections stay open.
- `Gate` is one object for the whole relay. It counts attempts, so that nobody can try all codes.
- All numbers are in `src/limits.js`. `src/runtime.js` is the only import from the Cloudflare runtime, so that the tests can replace it.

## Deploying from GitHub
Nothing has to be installed. The folder has to be in the branch `main` first.

1. In the Cloudflare dashboard open "Workers & Pages", "Create application", "GitHub".
2. The first time, GitHub opens and asks twice: to authorize the app "Cloudflare Workers & Pages" for your user, and to install it on your account. For the installation choose "Only select repositories" and there only the repository of this game, not "All repositories". This can be changed later in GitHub under "Settings", "Applications", "Installed GitHub Apps", "Configure".
3. Back in the dashboard choose the repository and fill in:

   | Field | Value |
   |---|---|
   | Name | `battle2027-relay`, exactly as `name` in `wrangler.jsonc`, otherwise the build fails |
   | Production branch | `main` |
   | Build command | empty |
   | Deploy command | `npx wrangler deploy` (the default) |
   | Root directory | `server/relay` |
   | Variables and secrets | none |

4. "Save and Deploy". The address is `<name>.<subdomain>.workers.dev`. The game needs it with `wss://` in front.
5. In "Settings", "Build":
   - "Branch control": clear "Enable Preview Builds". Otherwise every push to any branch starts a build.
   - "Build watch paths": include `server/relay/*`, exclude `server/relay/README.md, server/relay/test/*, server/relay/test.sh`. Otherwise every change of the game deploys the relay again.

**A deployment may end the games that are being played.** Both players then see that the connection is lost.

Check the result from the main folder of the project, with Godot:
```
tools/check_relay.sh wss://<name>.<subdomain>.workers.dev
```
It plays through `test/scenarios.txt` and measures the way there and back. It takes a good minute, because it stays below the limits. `--limits` also checks that wrong codes are limited, and that a pause does not help to get more of them.

## Limits

| What | Limit | Then |
|---|---|---|
| Message | 256 bytes, binary only | connection closed, the friend gets `gone` |
| Messages per connection | 30 a second, 120 at once (the game sends 20 a second) | the same |
| Waiting for the friend | 15 minutes | connection closed |
| One game | 6 hours | both connections closed |
| New rooms | 3 in 10 seconds per source, 30 in total | `refused busy` |
| Codes that lead to no game | 3 in 10 seconds per source, 30 in total | `refused busy`, also for right codes |

A source is an IPv4 address or the first 48 bits of an IPv6 address. Several players behind one address share its limit. The 10 seconds begin with the first attempt. They are so short because Cloudflare throws `Gate` out of memory after 10 quiet seconds: a longer limit would be forgotten, or would have to be written down, or a timer would have to keep `Gate` awake, which uses up the free plan. Only when Cloudflare restarts `Gate` for other reasons, for example with a new version, the counting begins anew before the time is over.

What this does not prevent:
- There are 1,048,576 codes. One source can try at most 25,920 a day, so it would find a room that is open all day with a chance of 2.5 %, and one that waits for two minutes with 0.003 %. With many addresses the chance is ten times higher for these two minutes, and 5 % for a whole day, because the free plan is used up after 50,000 wrong codes. Whoever hits a code gets into a stranger's game. There is nothing else to find.
- With at least ten addresses somebody can use up the 30 attempts for everybody, for as long as this goes on. Ten seconds later all is well again.
- Anybody who knows the address can use up the free plan for a day, simply by asking 100,000 times. The relay then does not answer until midnight UTC. It costs nothing on the free plan.

## What the free plan allows
Per day: 100,000 requests to the Worker, 100,000 requests to objects (20 messages count as one), 13,000 GB-s of objects in memory, 100,000 written rows. Everything starts anew at 00:00 UTC.

An hour of play is about 140,000 messages, which is 7,000 requests to objects, and at most 460 GB-s. That is enough for about **14 hours of play a day**, all games together. The Worker itself is asked only twice per game, and about four rows are written. Waiting for a friend costs next to nothing, and neither does `Gate`: it is only counted while it answers.

## What is stored
- **On disk:** nothing but the time when a room ends, without anything about the players. It is deleted with the room.
- **In memory, during a game:** the two connections.
- **In memory, for seconds:** who has made how many attempts. Not the address, but a hash of it with a random number that is thrown away together with it, with the first attempt after the 10 seconds or when `Gate` leaves the memory.
- **Logs:** none. They are switched off in `wrangler.jsonc`, because they would contain addresses and codes. Do not switch them on in the dashboard.

Cloudflare itself sees the addresses of the players, as any server on the internet does, and shows the owner of the account how many requests there were.

## Tests
```
server/relay/test.sh
```
It needs only macOS: the tests run in its own JavaScript engine, with a small copy of the Cloudflare runtime (`test/fake_runtime.js`). They take less than a second. They cannot show whether the real runtime does what its documentation says: `tools/check_relay.sh` does that.
