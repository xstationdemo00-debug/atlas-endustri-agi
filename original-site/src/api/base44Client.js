import {returnArgs,returnReceipt} from '@/lib/verificationQueue';
import {legalReviewArgs,legalReviewReceipt} from '@/lib/legalReadinessMutation';
import {legalReadinessRows} from '@/lib/legalReadiness';
import {pilotArgs,pilotList,pilotReceipt} from '@/lib/privatePilot';
import {privateOpportunityList,opportunityArgs,opportunityReceipt} from '@/lib/privateOpportunity';
import {publicationList,publicationArgs,publicationReceipt} from '@/lib/tenderPublication';
import {boundCredentials} from '@/lib/sessionIdentity';
import {quarantineUploadArgs,quarantineUploadReceipt} from '@/lib/companyQuarantineUpload';
import {noteArgs,noteList,noteReceipt,noteDeleteReceipt} from '@/lib/privateCertificateNotes';
import {sourceByteCount,sourceArgs,sourceReceipt,matchReceipt,csvCompareReceipt} from '@/lib/privateTenderSourceActions';
import {normalizePrivateTechnical} from '@/lib/privateTenderTechnical';
import {normalizeDraftList,normalizeDraftDetail,draftDetailArgs,draftCreateArgs,normalizeDraftReceipt,normalizeDraftDeletion} from '@/lib/privateTenderDrafts';
/**
 * Base44 compatibility adapter for the independent Atlas migration.
 *
 * - Neon Auth supplies a verified, short-lived JWT.
 * - Neon Data API enforces PostgreSQL row-level security.
 * - Own, newly-created records can be read/created/updated for a safe subset.
 * - Legacy Base44 records have no owner yet and remain inaccessible.
 * - Organization sharing, admin operations, and remaining cloud functions are disabled
 *   rather than pretending that a remote action succeeded.
 */
import { neonAuth } from '@/lib/neonAuthClient';
import { asLegacyCollection } from '@/lib/legacyCollection';
import { mergeById, normalizePublicWorkRequest, normalizeIncomingOffer, offerRpcArgs } from '@/lib/neonWorkflows';
import { canMarkSingleNotification,canMarkAllNotifications } from '@/lib/neonNotifications';
import {supportRpcArgs,adminSupportArgs,normalizeSupportTicket} from '@/lib/neonSupport';

const DATA_API = import.meta.env.VITE_NEON_DATA_API_URL || '';
const WRITABLE_ENTITY_TYPES = new Set(['Project', 'WorkRequest', 'Offer', 'WorkerProfile', 'Team', 'Company']);
const DENY_MESSAGE = 'Bu işlemin Base44 → Render/Neon aktarımı henüz tamamlanmadı.';
const unavailable = async () => { throw new Error(DENY_MESSAGE); };

async function credentials(expectedUserId) {
  if (!DATA_API) throw new Error('Bağımsız veri API bağlantısı kurulamadı.');
  return boundCredentials(neonAuth,expectedUserId);
}

async function requestResource(method, resource, query='', body, expectedUserId) {
  if (!['entity_records','published_work_requests','incoming_offers',
       'rpc/submit_work_request_offer','rpc/decide_work_request_offer',
       'rpc/current_member_role','rpc/admin_review_queue','rpc/admin_moderate_record',
       'rpc/verified_partner_directory','rpc/tender_matches','rpc/admin_tender_subscriptions','rpc/admin_set_tender_subscription_status','rpc/my_tender_preferences',
       'rpc/invite_company_member','rpc/list_company_members',
       'rpc/my_company_invitations','rpc/accept_company_invitation','rpc/mark_my_notifications',
       'rpc/return_incomplete_verification', 'rpc/my_company_verification_status', 'rpc/submit_company_verification', 'rpc/admin_company_verification_queue', 'rpc/admin_company_document_quarantine', 'rpc/my_company_document_quarantine', 'rpc/withdraw_company_document_quarantine',
       'rpc/admin_list_my_tender_analysis_drafts','rpc/admin_get_my_tender_analysis_draft','rpc/admin_create_tender_analysis_draft','rpc/admin_get_tender_draft_technical','rpc/admin_stage_tender_draft_source','rpc/admin_match_tender_draft_technical','rpc/admin_compare_tender_draft_csv','rpc/admin_delete_private_tender_draft','rpc/my_private_certificate_notes','rpc/create_private_certificate_note','rpc/delete_private_certificate_note','rpc/quarantine_company_document','rpc/admin_tender_publication_list','rpc/admin_set_tender_publication','rpc/admin_private_opportunity','rpc/admin_private_pilot','rpc/admin_set_legal_review_stage',
       'rpc/submit_my_support_ticket','rpc/admin_list_support_tickets','rpc/admin_update_support_ticket'].includes(resource)) {
    throw new Error('Desteklenmeyen Atlas veri yolu.');
  }
  const {token} = await credentials(expectedUserId);
  const headers = {
    Authorization: `Bearer ${token}`,
    'Accept-Profile': 'atlas_app',
    'Content-Profile': 'atlas_app',
    Accept: 'application/json',
  };
  if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    headers.Prefer = 'return=representation';
  }
  const response = await fetch(`${DATA_API}/${resource}${query || ''}`, {
    method,headers,credentials:'omit',cache:'no-store',
    body:body === undefined ? undefined : JSON.stringify(body),
  });
  const content = await response.text();
  let value;
  try { value = content ? JSON.parse(content) : null; } catch {value=null;}
  if (!response.ok) {
    const safe = typeof value?.message === 'string' ? value.message.slice(0,230)
      : typeof value?.details === 'string' ? value.details.slice(0,230) : '';
    throw new Error(safe || `Neon veri servisi isteği reddetti (${response.status}).`);
  }
  return value;
}
const request = (method,query,body,userId) => requestResource(method,'entity_records',query,body,userId);

function record(row) {
  if (!row || typeof row !== 'object') return null;
  const source = row.payload && typeof row.payload === 'object' && !Array.isArray(row.payload) ? row.payload : {};
  return {
    ...source,
    id: row.id,
    created_date: row.created_at,
    updated_date: row.updated_at,
    created_by: row.owner_auth_user_id,
    created_by_id: row.owner_auth_user_id,
  };
}

async function ownedRecords(type,userId) {
  if(userId===undefined)({userId}=await credentials());
  const result=[];
  for (let offset=0; offset<2000; offset+=100) {
    const q=`?select=id,payload,created_at,updated_at,owner_auth_user_id&entity_type=eq.${encodeURIComponent(type)}&order=created_at.desc&limit=100&offset=${offset}`;
    const page=await request('GET',q,undefined,userId);
    if (!Array.isArray(page)) throw new Error('Beklenmeyen veri yanıtı.');
    result.push(...page.map(record));
    if(page.length<100)break;
    if (offset>=1900) throw new Error('Çok fazla kayıt var; sunucu üzerinden sayfalama gerekiyor.');
  }
  return result;
}


async function visibleRecords(type) {
  const {userId}=await credentials();
  const owned = await ownedRecords(type,userId);
  if (type === 'WorkRequest') {
    const publicRows = await requestResource('GET','published_work_requests','?select=*&limit=100',undefined,userId);
    if (!Array.isArray(publicRows)) throw new Error('Yayımlanmış iş talepleri alınamadı.');
    return mergeById(owned, publicRows.map(normalizePublicWorkRequest));
  }
  if (type === 'Offer') {
    const incoming = await requestResource('GET','incoming_offers','?select=*&limit=200',undefined,userId);
    if (!Array.isArray(incoming)) throw new Error('Gelen teklifler alınamadı.');
    return mergeById(owned, incoming.map(normalizeIncomingOffer));
  }
  return owned;
}

function matches(record, criteria={}) {
  if (!criteria || !Object.keys(criteria).length) return true;
  return Object.entries(criteria).every(([key,match])=>{
    if(key==='$or' && Array.isArray(match))return match.some(q=>matches(record,q));
    if(key==='$and' && Array.isArray(match))return match.every(q=>matches(record,q));
    const current=record[key];
    if(match && typeof match==='object' && !Array.isArray(match)) {
      if ('$in' in match) return Array.isArray(match.$in) && match.$in.includes(current);
      if ('$ne' in match) return current!==match.$ne;
      if ('$gte' in match && !(current>=match.$gte)) return false;
      if ('$lte' in match && !(current<=match.$lte)) return false;
      if ('$exists' in match) return match.$exists ? current!==undefined : current===undefined;
      return true;
    }
    return current===match;
  });
}

function order(rows,sort='-created_date') {
  if(typeof sort!=='string' || !sort) return rows;
  const reverse=sort.startsWith('-');
  const column=reverse?sort.slice(1):sort;
  return rows.sort((a,b)=>{
    const l=a?.[column]??'',r=b?.[column]??'';
    const delta=typeof l==='number'&&typeof r==='number'?l-r:String(l).localeCompare(String(r),'tr');
    return reverse?-delta:delta;
  });
}

function entity(type) {
  if(type==='SupportTicket') return {
    list:async(sort='-created_date',limit=200)=>{
      const rows=await requestResource('POST','rpc/admin_list_support_tickets','',{p_limit:Math.min(200,Number(limit)||200)});
      if(!Array.isArray(rows))throw new Error('Destek yönetimi yanıtı geçersiz.');
      return asLegacyCollection(rows.map(normalizeSupportTicket));
    },
    update:async(id,patch={})=>{
      const {userId}=await credentials();
      const rows=await requestResource('POST','rpc/admin_list_support_tickets','',{p_limit:200},userId);
      const current=Array.isArray(rows)?rows.find(x=>x.id===id):null;
      if(!current)throw new Error('Destek kaydı bulunamadı veya yönetici yetkisi yok.');
      const result=await requestResource('POST','rpc/admin_update_support_ticket','',adminSupportArgs(current,patch),userId);
      if(!result?.ok)throw new Error('Destek kaydı güncellenemedi.');
      return normalizeSupportTicket({...current,...patch});
    },
    create:unavailable,delete:unavailable,
    filter:unavailable,get:unavailable,updateMany:unavailable,count:unavailable,
  };
  if (type==='CompanyMember') return {
    filter:async(criteria={})=>{
      if(!criteria?.company_id) throw new Error('Firma kimliği gerekli.');
      const rows=await requestResource('POST','rpc/list_company_members','',{p_company_id:criteria.company_id});
      return asLegacyCollection(Array.isArray(rows)?rows:[]);
    },
    list:unavailable,create:unavailable,update:unavailable,delete:unavailable,
  };
  const readOwn=async()=>visibleRecords(type);
  return {
    list:async(sort='-created_date',limit=100)=>asLegacyCollection(order(await readOwn(),sort).slice(0,Number(limit)||100)),
    filter:async(q={},opts={})=>asLegacyCollection(order((await readOwn()).filter(x=>matches(x,q)),opts?.sort||'-created_date').slice(0,Number(opts?.limit)||100)),
    count:async(q={})=>(await readOwn()).filter(x=>matches(x,q)).length,
    get:async(id)=>{const rows=await readOwn();const row=rows.find(x=>x.id===id);if(!row)throw new Error('Kayıt bulunamadı veya erişim yetkiniz yok.');return row;},
    aggregate:async({query={},groupBy}={})=>{
      const list=(await readOwn()).filter(x=>matches(x,query));
      if(!groupBy)return[];
      const groups=new Map();
      for(const x of list) groups.set(x[groupBy]||'Belirtilmedi',(groups.get(x[groupBy]||'Belirtilmedi')||0)+1);
      return [...groups].map(([key,count])=>({_id:key,count}));
    },
    create:async(data,expectedUserId)=>{
      if(!WRITABLE_ENTITY_TYPES.has(type))throw new Error(DENY_MESSAGE);
      if(type==='Offer') {
        const result=await requestResource('POST','rpc/submit_work_request_offer','',offerRpcArgs(data));
        if(!result?.ok||!result?.id)throw new Error('Teklif işlemi doğrulanamadı.');
        return { ...data,id:result.id,status:result.status,notification_status:result.notification_status };
      }
      const {userId}=await credentials(expectedUserId);
      const payload={...data};
      for(const key of ['id','created_date','updated_date','created_by'])delete payload[key];
      const rows=await request('POST','?select=*',[{entity_type:type,owner_auth_user_id:userId,payload}],userId);
      const result=Array.isArray(rows)?rows[0]:rows;
      if(!result?.id)throw new Error('Kayıt doğrulanamadı.');
      return record(result);
    },
    update:async(id,data,expectedUserId)=>{
      if(type==='Notification') {
        if(!canMarkSingleNotification(data))throw new Error('Bildirimde yalnızca okundu bilgisi değiştirilebilir.');
        const result=await requestResource('POST','rpc/mark_my_notifications','',{p_notification_id:id});
        if(!result?.ok || result.updated<1)throw new Error('Bu bildirim size ait değil veya zaten okunmuş.');
        return {id,is_read:true};
      }
      if(!WRITABLE_ENTITY_TYPES.has(type))throw new Error(DENY_MESSAGE);
      const {userId}=await credentials(expectedUserId);
      const existing=await ownedRecords(type,userId);
      const source=existing.find(x=>x.id===id);
      if(!source)throw new Error('Kayıt size ait değil veya bulunamadı.');
      const merged={...source,...data};
      for(const key of ['id','created_date','updated_date','created_by'])delete merged[key];
      const rows=await request('PATCH',`?id=eq.${encodeURIComponent(id)}&entity_type=eq.${encodeURIComponent(type)}&select=*`,{payload:merged},userId);
      const result=Array.isArray(rows)?rows[0]:rows;
      if(!result?.id)throw new Error('Güncelleme reddedildi veya kayıt bulunamadı.');
      return record(result);
    },
    delete:unavailable,
    updateMany:async(criteria={},patch={})=>{
      if(type==='Notification' && canMarkAllNotifications(criteria,patch)) {
        const result=await requestResource('POST','rpc/mark_my_notifications','',{p_notification_id:null});
        if(!result?.ok)throw new Error('Bildirimler güncellenemedi.');
        return result;
      }
      throw new Error(DENY_MESSAGE);
    },bulkCreate:unavailable,import:unavailable,
  };
}
const entities=new Proxy({}, {get:(_,type)=>type==='then'?undefined:entity(String(type))});
export const base44={
  entities,
  functions:{invoke:async(name,args={})=>{
    if (['returnIncompleteVerification','adminCompanyDocumentQuarantine','adminCompanyVerificationQueue',
         'myCompanyVerificationStatus','submitCompanyVerification'].includes(name)
        && (typeof args?.userId!=='string'||!args.userId.trim())) {
      throw Error('Firma işlemi için güncel oturum gerekli.');
    }
    if(name==='legalReviewStage'){
      if(typeof args.userId!=='string'||!args.userId)throw Error('Oturum gerekli.');
      const body=legalReviewArgs(args.id,args.updated_at,args.stage,args.confirm);
      return {data:legalReviewReceipt(await requestResource('POST','rpc/admin_set_legal_review_stage','',body,args.userId),body)};
    }
    if(name==='legalReadinessPreview'){
      if(typeof args.userId!=='string'||!args.userId)throw Error('Oturum gerekli.');
      const role=await requestResource('POST','rpc/current_member_role','',{},args.userId);
      if(role?.role!=='admin')throw Error('Yönetici yetkisi gerekli.');
      const rows=[];
      for(let offset=0;offset<2000;offset+=100){
        const query='?select=id,payload,updated_at,owner_auth_user_id,is_demo,legacy_source_id&entity_type=eq.LaunchComplianceTask&owner_auth_user_id=eq.'+encodeURIComponent(args.userId)+'&is_demo=eq.false&legacy_source_id=is.null&order=id.asc&limit=100&offset='+offset;
        const batch=await request('GET',query,undefined,args.userId);
        if(!Array.isArray(batch)||batch.some(row=>!row||row.owner_auth_user_id!==args.userId||row.is_demo!==false||row.legacy_source_id!==null))throw Error('Yasal hazırlık sahiplik yanıtı doğrulanamadı.');
        rows.push(...batch.map(record));
        if(batch.length<100)break;
        if(offset>=1900)throw Error('Yasal hazırlık kayıt sınırı aşıldı.');
      }
      return {data:legalReadinessRows(rows)};
    }
    if(name==='privatePilot'){
      if(typeof args.userId!=='string'||!args.userId)throw Error('Oturum gerekli.');
      const body=pilotArgs(args);
      const data=await requestResource('POST','rpc/admin_private_pilot','',body,args.userId);
      return {data:args.action==='list'?pilotList(args.kind,data):pilotReceipt(data,args.action==='create'?undefined:args.id)};
    }
    if(name==='privateOpportunity'){
      if(typeof args.userId!=='string'||!args.userId)throw Error('Oturum gerekli.');
      const body=opportunityArgs(args);
      const data=await requestResource('POST','rpc/admin_private_opportunity','',body,args.userId);
      return {data:args.action==='list'?privateOpportunityList(data):opportunityReceipt(data,args.action==='create'?undefined:args.id)};
    }
    if(name==='adminTenderPublicationList'||name==='adminSetTenderPublication'){
      if(typeof args.userId!=='string'||!args.userId)throw Error('Oturum gerekli.');
      if(name==='adminTenderPublicationList')return {data:publicationList(await requestResource('POST','rpc/admin_tender_publication_list','',{},args.userId))};
      const body=publicationArgs(args.id,args.updated_at,args.action,args.patch,args.confirm);
      return {data:publicationReceipt(await requestResource('POST','rpc/admin_set_tender_publication','',body,args.userId),args.id,args.action)};
    }
    if(name==='deletePrivateCertificateNote'){
      if(typeof args.userId!=='string'||!args.userId||args.confirm!=='SİL')throw Error('Açık silme onayı gerekli.');
      const {p_id}=draftDetailArgs(args.id);
      return {data:noteDeleteReceipt(await requestResource('POST','rpc/delete_private_certificate_note','',{p_id,p_confirm:true},args.userId),args.id)};
    }
    if(name==='uploadCompanyQuarantine'){
      if(typeof args.userId!=='string'||!args.userId||args.confirm!==true)throw Error('Açık yükleme onayı gerekli.');
      const body=quarantineUploadArgs(args.company_id,args.type,args.bytes);
      const data=await requestResource('POST','rpc/quarantine_company_document','',body,args.userId);
      return {data:quarantineUploadReceipt(data,args.bytes.length)};
    }
    if(name==='myPrivateCertificateNotes'||name==='createPrivateCertificateNote'){
      if(typeof args.userId!=='string'||!args.userId)throw new Error('Oturum gerekli.');
      if(name==='myPrivateCertificateNotes')return {data:noteList(await requestResource('POST','rpc/my_private_certificate_notes','',{},args.userId))};
      const body=noteArgs(args.requestId,args.form);
      return {data:noteReceipt(await requestResource('POST','rpc/create_private_certificate_note','',body,args.userId))};
    }
    if(name==='createPrivateTenderDraft'){
      if(typeof args.userId!=='string'||!args.userId)throw new Error('Oturum gerekli.');
      const body=draftCreateArgs(args.requestId,args.title,args.rows);
      const value=await requestResource('POST','rpc/admin_create_tender_analysis_draft','',body,args.userId);
      return {data:normalizeDraftReceipt(value,body.p_items.length)};
    }
    if(name==='stagePrivateTenderSource'){
      if(typeof args.userId!=='string'||!args.userId)throw new Error('Oturum gerekli.');
      const body=sourceArgs(args.id,args.kind,args.text);
      const value=await requestResource('POST','rpc/admin_stage_tender_draft_source','',body,args.userId);
      return {data:sourceReceipt(value,args.id,args.kind,sourceByteCount(args.text))};
    }
    if(name==='comparePrivateTenderCsv'){
      if(typeof args.userId!=='string'||!args.userId)throw new Error('Oturum gerekli.');
      const {p_id}=draftDetailArgs(args.id);
      if(!Number.isInteger(args.itemCount)||args.itemCount<1||args.itemCount>200)throw new Error('Geçersiz taslak kalem sayısı.');
      const value=await requestResource('POST','rpc/admin_compare_tender_draft_csv','',{p_draft_id:p_id},args.userId);
      return {data:csvCompareReceipt(value,args.id,args.itemCount)};
    }
    if(name==='matchPrivateTenderTechnical'){
      if(typeof args.userId!=='string'||!args.userId)throw new Error('Oturum gerekli.');
      const {p_id}=draftDetailArgs(args.id);
      if(!Number.isInteger(args.itemCount)||args.itemCount<1||args.itemCount>200)throw new Error('Geçersiz taslak kalem sayısı.');
      const value=await requestResource('POST','rpc/admin_match_tender_draft_technical','',{p_draft_id:p_id},args.userId);
      return {data:matchReceipt(value,args.id,args.itemCount)};
    }
    if(name==='getPrivateTenderTechnical'){
      if(typeof args.userId!=='string'||!args.userId)throw new Error('Oturum gerekli.');
      const {p_id}=draftDetailArgs(args.id);
      const value=await requestResource('POST','rpc/admin_get_tender_draft_technical','',{p_draft_id:p_id},args.userId);
      return {data:normalizePrivateTechnical(value,args.id,args.items)};
    }
    if(name==='deletePrivateTenderDraft'){
      if(typeof args.userId!=='string'||!args.userId||args.confirm!=='SİL')throw new Error('Açık silme onayı gerekli.');
      const {p_id}=draftDetailArgs(args.id);
      const value=await requestResource('POST','rpc/admin_delete_private_tender_draft','',{p_draft_id:p_id,p_confirm:true},args.userId);
      return {data:normalizeDraftDeletion(value,args.id)};
    }
    if(name==='listPrivateTenderDrafts')return {data:normalizeDraftList(await requestResource('POST','rpc/admin_list_my_tender_analysis_drafts','',{p_limit:50},args.userId))};
    if(name==='getPrivateTenderDraft')return {data:normalizeDraftDetail(await requestResource('POST','rpc/admin_get_my_tender_analysis_draft','',draftDetailArgs(args.id),args.userId),args.id)};
    if(name==='submitCompanyVerification') {
      const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
      if(typeof args?.company_id!=='string'||!uuid.test(args.company_id))throw new Error('Geçersiz firma kimliği.');
      const data=await requestResource('POST','rpc/submit_company_verification','',{p_company_id:args.company_id},args.userId);
      return {data};
    }
    if(name==='myCompanyDocumentQuarantine'||name==='withdrawCompanyDocumentQuarantine') {
      const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
      if(typeof args.company_id!=='string'||!uuid.test(args.company_id))throw new Error('Geçersiz firma kimliği.');
      const body={p_company_id:args.company_id};
      const withdrawal=name==='withdrawCompanyDocumentQuarantine';
      if(withdrawal){
        if(typeof args.upload_id!=='string'||!uuid.test(args.upload_id))throw new Error('Geçersiz belge kimliği.');
        body.p_upload_id=args.upload_id;
      }
      const data=await requestResource('POST',withdrawal?'rpc/withdraw_company_document_quarantine':'rpc/my_company_document_quarantine','',body,args.userId);
      return {data};
    }
    if(name==='returnIncompleteVerification'){
      const body=returnArgs(args);
      const result=await requestResource('POST','rpc/return_incomplete_verification','',body,args.userId);
      return {data:returnReceipt(result,body)};
    }
    if(name==='adminCompanyDocumentQuarantine') {
      const data=await requestResource('POST','rpc/admin_company_document_quarantine','',{p_limit:50},args.userId);
      return {data};
    }
    if(name==='adminCompanyVerificationQueue') {
      const data=await requestResource('POST','rpc/admin_company_verification_queue','',{p_limit:50},args.userId);
      return {data};
    }
    if(name==='myCompanyVerificationStatus') {
      if(typeof args?.company_id!=='string'||!args.company_id) throw new Error('Firma kimliği gerekli.');
      const data=await requestResource('POST','rpc/my_company_verification_status','',{p_company_id:args.company_id},args.userId);
      if(data?.ok!==true || data.company_id!==args.company_id || !['submitted','no_open_intake'].includes(data.intake_status)
        || !Array.isArray(data.evidence)) throw new Error('Firma başvuru durumu doğrulanamadı.');
      return {data};
    }
    if(name==='myTenderPreferences') {
      const data=await requestResource('POST','rpc/my_tender_preferences','',args);
      if(data?.ok!==true) throw new Error('Bildirim tercihleri doğrulanamadı.');
      return {data};
    }
    if(name==='setTenderSubscriptionStatus') {
      const status=args?.p_status;
      const id=args?.p_subscription_id;
      if(!id || !['suspended','cancelled'].includes(status)) throw new Error('Geçersiz abonelik işlemi.');
      const data=await requestResource('POST','rpc/admin_set_tender_subscription_status','',{
        p_subscription_id:id,p_status:status
      });
      if(data?.ok!==true || data?.status!==status || data?.id!==id) throw new Error('Abonelik durumu doğrulanamadı.');
      return {data};
    }
    if(name==='adminTenderSubscriptions') {
      const data=await requestResource('POST','rpc/admin_tender_subscriptions','',args);
      if(!data?.ok) throw new Error('Abonelik işlemi doğrulanamadı.');
      return {data};
    }
    if(name==='tenderMatches') {
      const scope=args?.scope??'my';
      if(!['my','admin'].includes(scope)) throw new Error('Geçersiz eşleştirme işlemi.');
      const data=await requestResource('POST','rpc/tender_matches','',{
        p_scope:scope,p_confirm_delivery:args?.confirm_delivery===true
      });
      if(!data?.ok) throw new Error('İhale eşleştirme işlemi doğrulanamadı.');
      return {data};
    }
    if(name==='verifiedPartnerDirectory') {
      const data=await requestResource('POST','rpc/verified_partner_directory','',{});
      return {data};
    }
    if(name==='submitSupportTicket'){
      const data=await requestResource('POST','rpc/submit_my_support_ticket','',supportRpcArgs(args));
      if(!data?.ok||!data?.ticket_code)throw new Error('Destek talebi kaydedilemedi.');
      return {data};
    }
    if(name==='myCompanyInvitations')
      return requestResource('POST','rpc/my_company_invitations','',{});
    if(name==='acceptCompanyInvitation') {
      if(!args?.invitation_id)throw new Error('Davet kimliği gerekli.');
      const result=await requestResource('POST','rpc/accept_company_invitation','',{p_invitation_id:args.invitation_id});
      return {data:result};
    }
    if(name==='inviteCompanyMember') {
      if(!args?.company_id || !args?.email)throw new Error('Firma ve e-posta gerekli.');
      const result=await requestResource('POST','rpc/invite_company_member','',{
        p_company_id:args.company_id,p_email:args.email
      });
      return {data:result};
    }
    if(name==='currentMemberRole')
      return requestResource('POST','rpc/current_member_role','',{},args.userId);
    if(name==='adminReviewQueue')
      return requestResource('POST','rpc/admin_review_queue','',{});
    if(name==='adminModerateRecord') {
      if(!args?.record_id||!['approve','reject'].includes(args?.decision))
        throw new Error('Onay işlemi için geçerli kayıt ve karar gerekli.');
      return requestResource('POST','rpc/admin_moderate_record','',{
        p_record_id:args.record_id,
        p_decision:args.decision,
        p_checks:args.checks||{},
        p_note:String(args.note||'')
      });
    }
    if(name==='decideOffer') {
      if(!args?.offer_id||!['accept','reject','shortlist'].includes(args?.decision)) throw new Error('Geçersiz karar.');
      return requestResource('POST','rpc/decide_work_request_offer','',
        {p_offer_id:args.offer_id,p_decision:args.decision});
    }
    throw new Error(DENY_MESSAGE);
  }},
  integrations:{Core:new Proxy({}, {get:()=>unavailable})},
  app:{getPublicSettings:async()=>({public_settings:{}})},
  auth:{
    me:async()=>{const data=await neonAuth?.getSession();const u=data?.data?.user;if(!u?.id)throw new Error('Giriş yapılmadı.');return{id:u.id,email:u.email,full_name:u.name,role:'member'};},
    logout:async()=>{try{await neonAuth?.signOut();}finally{window.location.hash='#/login';}},
    isAuthenticated:async()=>{const s=await neonAuth?.getSession();return Boolean(s?.data?.user?.id);},
    redirectToLogin:()=>{window.location.hash='#/login';},
    register:unavailable,verifyOtp:unavailable,resendOtp:unavailable,
    resetPasswordRequest:unavailable,resetPassword:unavailable,
    loginWithProvider:unavailable,setToken:unavailable,
  }
};
