// All numbers of the relay. Not in index.js: the main file of a Worker may export only its handlers and classes.

// Has to be the same as in game/net/room_code.gd. 32 symbols, so every symbol is five random bits.
export const SYMBOLS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
export const CODE_LENGTH = 4;
// So often a new code is tried when a room is taken.
export const CODE_ATTEMPTS = 5;

export const MAX_MESSAGE_BYTES = 256;
// The game sends 20 messages a second. After a short break in the connection more of them arrive at once.
export const MESSAGES_PER_SECOND = 30;
export const MESSAGE_BURST = 120;

// So long a room waits for the second player, and so long a game may last.
export const WAITING_MSEC = 15 * 60 * 1000;
export const GAME_MSEC = 6 * 60 * 60 * 1000;
// Whoever has got "gone" or "refused" closes the connection itself. After this time the relay does it.
export const FAREWELL_MSEC = 2000;

// Attempts within one window: from one source, and from all of them together. Only codes that led to no game count as
// joins. The windows are short, so that nobody is kept out for long.
export const WINDOW_MSEC = 60 * 1000;
export const ATTEMPTS_PER_SOURCE = { create: 10, join: 10 };
export const ATTEMPTS_IN_TOTAL = { create: 60, join: 120 };
