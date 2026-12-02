export function todayLocal(now = new Date()) {
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

export function travelDateIssue(destination, start, end, today = todayLocal()) {
  if (!destination.trim()) return start || end ? 'Add a destination for these dates.' : null;
  if (!start || !end) return 'Choose a departure and return date so travelers can find you.';
  if (end < start) return 'Your return date must be on or after your departure.';
  if (end < today) return 'Choose a trip that has not ended yet.';
  return null;
}

export function formatTravelDates(start, end) {
  if (!start || !end) return '';
  const options = { month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC' };
  const from = new Date(`${start}T12:00:00Z`);
  const to = new Date(`${end}T12:00:00Z`);
  if (Number.isNaN(+from) || Number.isNaN(+to)) return '';
  return `${from.toLocaleDateString('en', options)} – ${to.toLocaleDateString('en', options)}`;
}
