import type { QuoteItem } from '../types/lulama';

const RAW_QUOTES: string[] = [
  'Keep moving. Your story is still being written.',
  'Discipline is choosing what you want most.',
  'Small steps still move you forward.',
  'Stay focused. Your future is listening.',
  'Silence the noise. Let your work answer.',
  'Begin before you feel ready.',
  'Consistency turns quiet hours into momentum.',
  'Protect your peace and keep your pace.',
  'Great work is built one honest session at a time.',
  'Do not rush the season where your roots grow deep.',
  'Show up on the days nobody is watching.',
  'Clarity follows action, rarely the other way around.',
  'You are closer than your doubts admit.',
  'Build something your future self will thank you for.',
  'Let effort be louder than excuses.',
  'Even slow progress laps sitting still.',
  'Finish what you started with quiet pride.',
  'Your rhythm does not have to match anyone else.',
  'Keep your standards high and your distractions low.',
  'Rest when you need to, never quit when you are tired.',
  'Every master started with an uncertain first draft.',
  'Patience is strength moving at deliberate speed.',
  'Turn pressure into precision.',
  'Make today count for something real.',
  'Trust the hours you put in behind closed doors.',
  'One clear hour beats five scattered ones.',
  'Focus is a form of self-respect.',
  'Stay curious, stay grounded, stay in motion.',
  'Nothing grows in comfort; step into the stretch.',
  'Do the hard thing first and own the rest of the day.',
  'Steady hands build lasting things.',
  'Keep creating even when the room is quiet.',
  'A calm mind hears what others miss.',
  'Measure your day by intention, not urgency.',
  'Good taste takes time. Good craft takes grit.',
  'You already have enough to take the next step.',
  'Let setbacks sharpen your aim, not shrink it.',
  'Respect the process and the results will follow.',
  'Stay humble in triumph, unbroken in delay.',
  'Light the lamp before complaining about the dark.',
  'Your attention is your most valuable instrument.',
  'Play the long game with daily honesty.',
  'Keep promises you make to yourself.',
  'Strength is staying gentle while staying firm.',
  'Dream vividly, execute plainly.',
  'Today is another clean page.',
  'Deep work leaves a deep mark.',
  'Choose progress over perfection every morning.',
  'Let music hold the space while you build.',
  'Own your pace. Own your sound.',
  'You were not made to drift.',
  'Keep learning until the difficult feels natural.',
  'Breathe, reset, and strike the next note.',
  'Courage is often just five more minutes of trying.',
  'Hold the vision; adjust the steps.',
  'Do small things with unmistakable care.',
  'No shortcut outlasts real skill.',
  'Be present in the work in front of you.',
  'Direction matters more than speed.',
  'Stay true to the craft.',
  'One song, one breath, one step at a time.',
  'Let discipline carry you when motivation fades.',
  'Make space for what actually matters.',
  'Keep building. The quiet work compounds.',
];

export const BUNDLED_QUOTES: QuoteItem[] = RAW_QUOTES.map((text, idx) => ({
  id: `q-${idx + 1}`,
  text,
}));

const SEVEN_DAYS_MS = 7 * 24 * 60 * 60 * 1000;

export function pickQuoteForSession(
  quotes: QuoteItem[],
  nowMs: number = Date.now(),
): QuoteItem {
  if (quotes.length === 0) {
    return { id: 'q-fallback', text: 'Keep moving. Your story is still being written.' };
  }
  const pinned = quotes.find((q) => q.pinned);
  if (pinned) return pinned;

  const eligible = quotes.filter(
    (q) => !q.lastShownAt || nowMs - q.lastShownAt >= SEVEN_DAYS_MS,
  );
  const pool = eligible.length > 0 ? eligible : quotes;
  const idx = Math.floor(Math.random() * pool.length);
  return pool[idx];
}
