import test from 'node:test';
import assert from 'node:assert/strict';

import {
  applySeekClamp,
  computeHoldSeekStep,
  formatHoldBubble,
} from './holdSeek';
import { enforceAppNameInput, validateAppName } from './identity';
import { parseVoiceCommand } from './voiceParser';
import { pickNextDiscovery } from './discovery';
import {
  contrastRatio,
  pickContrastingText,
  quantizeRgbaPixels,
} from './atmosphere';
import { decodeSkinCode, encodeSkinCode, SKIN_PRESETS } from './skinCodec';
import { getActiveLyricIndex, parseLrc, serializeLrc } from './lrcParser';
import { computeFadeVolume } from './sleepTimer';
import {
  clearUpNext,
  enqueueNext,
  moveQueueItem,
  removeAtQueueIndex,
} from './queueLogic';
import {
  detectAudioFormat,
  inferFromFilename,
  parseId3v1,
  parseId3v2,
} from './audioTags';
import type { Playlist, Track } from '../types/lulama';

const FIXTURE_TRACKS: Track[] = [
  {
    id: 't1',
    title: 'Midnight Reverie',
    artist: 'The Quiet Hours',
    album: 'The Quiet Hours',
    genre: 'Ambient',
    durationSec: 232,
    trackNumber: 1,
    format: 'FLAC',
    artworkUrl: '/assets/brand/default_artwork.jpg',
    palette: { dominant: '#1558C9', vibrant: '#1558C9', dark: '#030407' },
    playCount: 4,
    addedAt: 1000,
    liked: true,
    lyrics: [],
  },
  {
    id: 't2',
    title: 'Low Tide',
    artist: 'Kesi',
    album: 'Shorelines',
    genre: 'Soul',
    durationSec: 250,
    trackNumber: 1,
    format: 'FLAC',
    artworkUrl: '/assets/brand/default_artwork.jpg',
    palette: { dominant: '#2B8993', vibrant: '#288996', dark: '#072226' },
    playCount: 0,
    addedAt: 2000,
    liked: false,
    lyrics: [],
  },
  {
    id: 't3',
    title: 'Salt Lines',
    artist: 'Kesi',
    album: 'Shorelines',
    genre: 'Soul',
    durationSec: 213,
    trackNumber: 2,
    format: 'MP3',
    artworkUrl: '/assets/brand/default_artwork.jpg',
    palette: { dominant: '#2B8993', vibrant: '#288996', dark: '#072226' },
    playCount: 0,
    addedAt: 2001,
    liked: false,
    lyrics: [],
  },
  {
    id: 't4',
    title: 'Gold Dust',
    artist: 'Thandi Rae',
    album: 'Ember Season',
    genre: 'Afro House',
    durationSec: 226,
    trackNumber: 1,
    format: 'FLAC',
    artworkUrl: '/assets/brand/default_artwork.jpg',
    palette: { dominant: '#E85A1B', vibrant: '#D45218', dark: '#2E1004' },
    playCount: 0,
    addedAt: 3000,
    liked: false,
    lyrics: [],
  },
];

const FIXTURE_PLAYLISTS: Playlist[] = [
  {
    id: 'pl-1',
    name: 'Morning Run',
    trackIds: ['t4', 't1'],
    createdAt: 1000,
  },
];

test('hold-to-seek timing obeys 350ms detect and 2s acceleration', () => {
  assert.equal(computeHoldSeekStep(0, 5), 0);
  assert.equal(computeHoldSeekStep(349, 5), 0);
  assert.equal(computeHoldSeekStep(350, 5), 5);
  assert.equal(computeHoldSeekStep(1999, 5), 5);
  assert.equal(computeHoldSeekStep(2000, 5), 10);
  assert.equal(computeHoldSeekStep(400, 10), 10);
  assert.equal(computeHoldSeekStep(2100, 10), 20);
  assert.equal(computeHoldSeekStep(400, 15), 15);
  assert.equal(computeHoldSeekStep(2500, 15), 30);
});

test('hold-to-seek clamps between 0 and duration - 1 and formats bubble', () => {
  assert.equal(applySeekClamp(10, -25, 200), 0);
  assert.equal(applySeekClamp(190, 25, 200), 199);
  assert.equal(applySeekClamp(93, 25, 232), 118);
  assert.equal(formatHoldBubble(25, 118), '+25 s → 1:58');
  assert.equal(formatHoldBubble(-15, 45), '−15 s → 0:45');
});

test('app name validator enforces 1..15 characters', () => {
  assert.equal(validateAppName('').valid, false);
  assert.equal(validateAppName('   ').valid, false);
  assert.equal(validateAppName('L').valid, true);
  assert.equal(validateAppName('Phathutshedzo').length, 13);
  assert.equal(validateAppName('Phathutshedzo').valid, true);
  assert.equal(validateAppName('123456789012345').valid, true);
  assert.equal(validateAppName('1234567890123456').valid, false);
  assert.equal(enforceAppNameInput('1234567890123456'), '123456789012345');
});

test('voice parser handles >= 40 distinct commands accurately without AI', () => {
  const lib = { tracks: FIXTURE_TRACKS, playlists: FIXTURE_PLAYLISTS };
  const cases: Array<[string, (r: ReturnType<typeof parseVoiceCommand>) => boolean]> = [
    ['play', (r) => r.matched && r.type === 'transport' && r.action === 'play'],
    ['resume', (r) => r.matched && r.type === 'transport' && r.action === 'play'],
    ['start music', (r) => r.matched && r.type === 'transport' && r.action === 'play'],
    ['pause', (r) => r.matched && r.type === 'transport' && r.action === 'pause'],
    ['pause music', (r) => r.matched && r.type === 'transport' && r.action === 'pause'],
    ['stop', (r) => r.matched && r.type === 'transport' && r.action === 'stop'],
    ['stop music', (r) => r.matched && r.type === 'transport' && r.action === 'stop'],
    ['next', (r) => r.matched && r.type === 'track' && r.action === 'next'],
    ['next song', (r) => r.matched && r.type === 'track' && r.action === 'next'],
    ['skip', (r) => r.matched && r.type === 'track' && r.action === 'next'],
    ['skip track', (r) => r.matched && r.type === 'track' && r.action === 'next'],
    ['back', (r) => r.matched && r.type === 'track' && r.action === 'previous'],
    ['previous', (r) => r.matched && r.type === 'track' && r.action === 'previous'],
    ['previous song', (r) => r.matched && r.type === 'track' && r.action === 'previous'],
    ['volume 50', (r) => r.matched && r.type === 'volume' && r.level === 50],
    ['volume fifty percent', (r) => r.matched && r.type === 'volume' && r.level === 50],
    ['volume thirty', (r) => r.matched && r.type === 'volume' && r.level === 30],
    ['set volume to 85', (r) => r.matched && r.type === 'volume' && r.level === 85],
    ['volume up', (r) => r.matched && r.type === 'volume' && r.delta === 10],
    ['volume down', (r) => r.matched && r.type === 'volume' && r.delta === -10],
    ['mute', (r) => r.matched && r.type === 'volume' && r.muted === true],
    ['unmute', (r) => r.matched && r.type === 'volume' && r.muted === false],
    ['shuffle on', (r) => r.matched && r.type === 'shuffle' && r.enabled === true],
    ['turn shuffle on', (r) => r.matched && r.type === 'shuffle' && r.enabled === true],
    ['shuffle off', (r) => r.matched && r.type === 'shuffle' && r.enabled === false],
    ['repeat one', (r) => r.matched && r.type === 'repeat' && r.mode === 'one'],
    ['repeat all', (r) => r.matched && r.type === 'repeat' && r.mode === 'all'],
    ['repeat off', (r) => r.matched && r.type === 'repeat' && r.mode === 'off'],
    ['forward 30 seconds', (r) => r.matched && r.type === 'seek' && r.deltaSec === 30],
    ['forward ten seconds', (r) => r.matched && r.type === 'seek' && r.deltaSec === 10],
    ['back 10 seconds', (r) => r.matched && r.type === 'seek' && r.deltaSec === -10],
    ['rewind 15 seconds', (r) => r.matched && r.type === 'seek' && r.deltaSec === -15],
    ['play artist Thandi', (r) => r.matched && r.type === 'playMatch' && r.kind === 'artist'],
    ['play artist Kesi', (r) => r.matched && r.type === 'playMatch' && r.kind === 'artist'],
    ['play album Shorelines', (r) => r.matched && r.type === 'playMatch' && r.kind === 'album'],
    ['play playlist Morning Run', (r) => r.matched && r.type === 'playMatch' && r.kind === 'playlist'],
    ['play Gold Dust', (r) => r.matched && r.type === 'playMatch' && r.kind === 'song'],
    ['play Midnite Reverie', (r) => r.matched && r.type === 'playMatch' && r.kind === 'song'],
    ['like this', (r) => r.matched && r.type === 'like'],
    ['sleep in 20 minutes', (r) => r.matched && r.type === 'sleep' && r.minutes === 20],
    ['sleep in fifteen minutes', (r) => r.matched && r.type === 'sleep' && r.minutes === 15],
    ['bass up', (r) => r.matched && r.type === 'bass' && r.deltaDb > 0],
    ['bass down', (r) => r.matched && r.type === 'bass' && r.deltaDb < 0],
    ['gobbledygook xyz', (r) => !r.matched],
  ];

  assert.ok(cases.length >= 40, 'Should test at least 40 voice phrases');
  for (const [phrase, check] of cases) {
    const res = parseVoiceCommand(phrase, lib);
    assert.ok(check(res), `Failed voice phrase: "${phrase}" -> ${JSON.stringify(res)}`);
  }
});

test('discovery box alternates song/album, avoids last 10, and handles all-played / empty', () => {
  const res1 = pickNextDiscovery({
    tracks: FIXTURE_TRACKS,
    recentPickIds: [],
    lastKind: 'album',
    labelIndex: 0,
  });
  assert.equal(res1.mode, 'unplayed');
  assert.equal(res1.kind, 'song');
  assert.equal(res1.track?.playCount, 0);

  const res2 = pickNextDiscovery({
    tracks: FIXTURE_TRACKS,
    recentPickIds: res1.recentPickIds,
    lastKind: res1.kind,
    labelIndex: 1,
  });
  assert.equal(res2.kind, 'album');
  assert.notEqual(res2.track?.id, res1.track?.id);

  // All played fallback
  const playedAll = FIXTURE_TRACKS.map((t, i) => ({ ...t, playCount: i + 1 }));
  const rediscover = pickNextDiscovery({
    tracks: playedAll,
    recentPickIds: [],
    lastKind: 'song',
    labelIndex: 0,
  });
  assert.equal(rediscover.mode, 'rediscover');
  assert.ok(rediscover.track);

  // Empty library
  const empty = pickNextDiscovery({
    tracks: [],
    recentPickIds: [],
    lastKind: 'song',
    labelIndex: 0,
  });
  assert.equal(empty.mode, 'empty');
  assert.equal(empty.track, null);
});

test('atmosphere contrast check and monochrome pixel quantizer work deterministically', () => {
  assert.ok(contrastRatio('#D4FF24', '#030407') >= 15);
  assert.equal(pickContrastingText('#D4FF24'), '#030407');
  assert.equal(pickContrastingText('#030407'), '#FFFFFF');

  const mono = [120, 120, 120, 255, 40, 40, 40, 255, 220, 220, 220, 255];
  const monoPalette = quantizeRgbaPixels(mono);
  assert.equal(monoPalette.vibrant, '#1558C9');

  const orange = [232, 90, 27, 255, 232, 90, 27, 255, 200, 70, 20, 255];
  const orangePalette = quantizeRgbaPixels(orange);
  assert.notEqual(orangePalette.vibrant, '#1558C9');
});

test('skin share code encodes and decodes cleanly', () => {
  const original = SKIN_PRESETS[2];
  const code = encodeSkinCode(original);
  const decoded = decodeSkinCode(code);
  assert.ok(decoded);
  assert.equal(decoded.tone, original.tone);
  assert.equal(decoded.glow, original.glow);
  assert.equal(decoded.accent, original.accent);
  assert.equal(decoded.player, original.player);
  assert.equal(decodeSkinCode('invalid-code'), null);
});

test('LRC parser parses timestamps, tracks active line, and serializes cleanly', () => {
  const lrc = '[00:00.00] First line\n[00:12.50] Second line\n[00:25.00] Third line';
  const parsed = parseLrc(lrc);
  assert.equal(parsed.length, 3);
  assert.equal(getActiveLyricIndex(parsed, 5), 0);
  assert.equal(getActiveLyricIndex(parsed, 13), 1);
  assert.equal(getActiveLyricIndex(parsed, 40), 2);
  const serialized = serializeLrc(parsed);
  assert.ok(serialized.includes('[00:12.50] Second line'));
});

test('sleep timer fade ramps down over last 10 seconds', () => {
  assert.equal(computeFadeVolume(20, true, 0.8), 0.8);
  assert.equal(computeFadeVolume(5, true, 0.8), 0.4);
  assert.equal(computeFadeVolume(0, true, 0.8), 0);
  assert.equal(computeFadeVolume(5, false, 0.8), 0.8);
});

test('queue operations preserve current track and indices', () => {
  const q1 = enqueueNext(['a', 'b', 'c'], 0, 'd');
  assert.deepEqual(q1, ['a', 'd', 'b', 'c']);
  const moved = moveQueueItem(q1, 0, 2, 1);
  assert.deepEqual(moved.queueIds, ['a', 'b', 'd', 'c']);
  const removed = removeAtQueueIndex(moved.queueIds, 0, 2);
  assert.deepEqual(removed.queueIds, ['a', 'b', 'c']);
  const cleared = clearUpNext(removed.queueIds, 1);
  assert.deepEqual(cleared.queueIds, ['b']);
  assert.equal(cleared.currentIndex, 0);
});

test('audioTags parses real ID3v2 frames, ID3v1 tail, format, and filename metadata', () => {
  assert.equal(detectAudioFormat('track.mp3'), 'MP3');
  assert.equal(detectAudioFormat('song.m4a'), 'AAC');
  assert.equal(detectAudioFormat('hi_res.flac'), 'FLAC');
  assert.equal(detectAudioFormat('notes.txt'), null);

  const inferred = inferFromFilename(
    '03 - Burna Boy - City Boys.mp3',
    'Music/I Told Them/03 - Burna Boy - City Boys.mp3',
  );
  assert.equal(inferred.trackNumber, 3);
  assert.equal(inferred.artist, 'Burna Boy');
  assert.equal(inferred.title, 'City Boys');
  assert.equal(inferred.album, 'I Told Them');

  // Build synthetic ID3v2.3 binary header with TIT2 + TPE1 frames
  const enc = new TextEncoder();
  const titleVal = enc.encode('My Phone Track');
  const tit2Payload = new Uint8Array([3, ...titleVal]); // encoding 3 = UTF-8
  const artistVal = enc.encode('Local Artist');
  const tpe1Payload = new Uint8Array([3, ...artistVal]);

  const makeFrame = (id: string, payload: Uint8Array) => {
    const out = new Uint8Array(10 + payload.length);
    for (let i = 0; i < 4; i++) out[i] = id.charCodeAt(i);
    const sz = payload.length;
    out[4] = (sz >>> 24) & 0xff;
    out[5] = (sz >>> 16) & 0xff;
    out[6] = (sz >>> 8) & 0xff;
    out[7] = sz & 0xff;
    out.set(payload, 10);
    return out;
  };

  const f1 = makeFrame('TIT2', tit2Payload);
  const f2 = makeFrame('TPE1', tpe1Payload);
  const totalTagSize = f1.length + f2.length;
  const id3 = new Uint8Array(10 + totalTagSize);
  id3[0] = 0x49;
  id3[1] = 0x44;
  id3[2] = 0x33;
  id3[3] = 3; // ID3v2.3
  id3[6] = (totalTagSize >>> 21) & 0x7f;
  id3[7] = (totalTagSize >>> 14) & 0x7f;
  id3[8] = (totalTagSize >>> 7) & 0x7f;
  id3[9] = totalTagSize & 0x7f;
  id3.set(f1, 10);
  id3.set(f2, 10 + f1.length);

  const parsedV2 = parseId3v2(id3);
  assert.equal(parsedV2.title, 'My Phone Track');
  assert.equal(parsedV2.artist, 'Local Artist');

  // ID3v1 tail test
  const tail = new Uint8Array(128);
  tail[0] = 0x54;
  tail[1] = 0x41;
  tail[2] = 0x47;
  tail.set(enc.encode('V1 Song'), 3);
  tail.set(enc.encode('V1 Artist'), 33);
  tail.set(enc.encode('V1 Album'), 63);
  tail.set(enc.encode('2024'), 93);
  const parsedV1 = parseId3v1(tail);
  assert.equal(parsedV1.title, 'V1 Song');
  assert.equal(parsedV1.artist, 'V1 Artist');
  assert.equal(parsedV1.album, 'V1 Album');
  assert.equal(parsedV1.year, 2024);
});
