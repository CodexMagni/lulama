export function enqueueNext(
  queueIds: string[],
  currentIndex: number,
  trackId: string,
): string[] {
  const filtered = queueIds.filter((id, idx) => idx === currentIndex || id !== trackId);
  const nextPos = Math.min(filtered.length, Math.max(0, currentIndex + 1));
  const copy = [...filtered];
  copy.splice(nextPos, 0, trackId);
  return copy;
}

export function enqueueEnd(queueIds: string[], trackId: string): string[] {
  if (queueIds.includes(trackId)) return queueIds;
  return [...queueIds, trackId];
}

export function removeAtQueueIndex(
  queueIds: string[],
  currentIndex: number,
  removeIndex: number,
): { queueIds: string[]; currentIndex: number } {
  if (removeIndex < 0 || removeIndex >= queueIds.length) {
    return { queueIds, currentIndex };
  }
  const next = queueIds.filter((_, idx) => idx !== removeIndex);
  let nextCur = currentIndex;
  if (removeIndex < currentIndex) {
    nextCur = Math.max(0, currentIndex - 1);
  } else if (removeIndex === currentIndex) {
    nextCur = Math.min(Math.max(0, next.length - 1), currentIndex);
  }
  return { queueIds: next, currentIndex: nextCur };
}

export function moveQueueItem(
  queueIds: string[],
  currentIndex: number,
  fromIndex: number,
  toIndex: number,
): { queueIds: string[]; currentIndex: number } {
  if (
    fromIndex < 0 ||
    fromIndex >= queueIds.length ||
    toIndex < 0 ||
    toIndex >= queueIds.length ||
    fromIndex === toIndex
  ) {
    return { queueIds, currentIndex };
  }
  const currentId = queueIds[currentIndex];
  const copy = [...queueIds];
  const [moved] = copy.splice(fromIndex, 1);
  copy.splice(toIndex, 0, moved);
  const nextCur = currentId ? copy.indexOf(currentId) : currentIndex;
  return {
    queueIds: copy,
    currentIndex: nextCur === -1 ? currentIndex : nextCur,
  };
}

export function clearUpNext(
  queueIds: string[],
  currentIndex: number,
): { queueIds: string[]; currentIndex: number } {
  if (queueIds.length === 0) return { queueIds: [], currentIndex: 0 };
  const current = queueIds[currentIndex] ?? queueIds[0];
  return { queueIds: [current], currentIndex: 0 };
}

export function shuffleKeepingCurrent(
  queueIds: string[],
  currentIndex: number,
  rng: () => number = Math.random,
): { queueIds: string[]; currentIndex: number } {
  if (queueIds.length <= 1) return { queueIds, currentIndex };
  const current = queueIds[currentIndex];
  const rest = queueIds.filter((_, idx) => idx !== currentIndex);
  for (let i = rest.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [rest[i], rest[j]] = [rest[j], rest[i]];
  }
  return {
    queueIds: [current, ...rest],
    currentIndex: 0,
  };
}
