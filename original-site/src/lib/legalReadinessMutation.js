const stages=new Set(['todo','in_review','in_progress']);
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const timestamp=/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/;
const validStamp=value=>typeof value==='string'&&timestamp.test(value)&&Number.isFinite(Date.parse(value));
export function legalReviewArgs(id,updatedAt,stage,confirm){
 if(typeof id!=='string'||!uuid.test(id)||!validStamp(updatedAt)||!stages.has(stage)||confirm!==true)throw Error('Geçersiz veya onaysız inceleme işlemi.');
 return {p_id:id,p_expected_updated_at:updatedAt,p_stage:stage,p_confirm:true};
}
export function legalReviewReceipt(data,args){
 if(!data||data.ok!==true||data.id!==args.p_id||data.stage!==args.p_stage||!validStamp(data.updated_at)||typeof data.changed!=='boolean')throw Error('İnceleme makbuzu doğrulanamadı.');
 return {id:data.id,stage:data.stage,updated_at:data.updated_at,changed:data.changed};
}

export function legalReviewVersion(row){
 return row&&typeof row.id==='string'&&uuid.test(row.id)&&stages.has(row.status)&&validStamp(row.updated_date)?row.updated_date:null;
}
export function legalReviewRefreshed(rows,receipt){
 return Array.isArray(rows)&&receipt!=null&&rows.some(row=>row.id===receipt.id&&row.status===receipt.stage&&row.review_version===receipt.updated_at);
}
