// Legal readiness preview: no approval or paid-operation authority.
import {legalReviewVersion} from './legalReadinessMutation.js';
const statuses = new Set(['todo','in_review','in_progress','done','not_applicable']);
const priorities = new Set(['critical','high','normal']);
const stringField = value => typeof value === 'string' ? value : '';
export function legalReadinessRows(rows) {
 if(!Array.isArray(rows))throw Error('Geçersiz yasal hazırlık yanıtı.');
 const seen = new Set();
 return rows.map(row=>{
  if(!row||typeof row.id!=='string'||!row.id.trim()||typeof row.title!=='string'||!row.title.trim()||seen.has(row.id))throw Error('Geçersiz yasal hazırlık kaydı.');
  seen.add(row.id);
  let official_url='';
  try {const u=new URL(row.official_url);if(u.protocol==='https:'&&!u.username&&!u.password)official_url=u.href;}catch{}
  const priority=priorities.has(row.priority)?row.priority:'critical';
  return {id:row.id,review_version:legalReviewVersion(row),title:row.title,category:stringField(row.category),description:stringField(row.description),responsible:stringField(row.responsible),notes:stringField(row.notes),official_url,priority,status:statuses.has(row.status)?row.status:'todo',blocks_paid_operations:priority==='critical'||row.blocks_paid_operations!==false};
 });
}
export function legalReadinessSummary(rows){
 return {total:rows.length,reportedDone:rows.filter(x=>x.status==='done').length,
 critical:rows.filter(x=>x.priority==='critical').length};
}
