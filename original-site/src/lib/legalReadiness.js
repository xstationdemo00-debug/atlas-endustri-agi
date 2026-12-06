// Read-only legal readiness preview: no approval or paid-operation authority.
export function legalReadinessRows(rows) {
 if(!Array.isArray(rows))throw Error('Geçersiz yasal hazırlık yanıtı.');
 return rows.map(row=>{
  if(!row||typeof row.id!=='string'||typeof row.title!=='string')throw Error('Geçersiz yasal hazırlık kaydı.');
  let official_url='';
  try {const u=new URL(row.official_url);if(u.protocol==='https:'&&!u.username&&!u.password)official_url=u.href;}catch{}
  return {...row,official_url};
 });
}
export function legalReadinessSummary(rows){
 return {total:rows.length,reportedDone:rows.filter(x=>x.status==='done').length,
 critical:rows.filter(x=>x.priority==='critical').length};
}
