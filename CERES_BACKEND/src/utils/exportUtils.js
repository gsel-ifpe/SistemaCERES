
export function toCSV(data){
  if(!Array.isArray(data)) return '';
  const keys = Object.keys(data[0] || {});
  const rows = data.map(r => keys.map(k => JSON.stringify(r[k] ?? '')).join(','));
  return keys.join(',') + '\n' + rows.join('\n');
}
