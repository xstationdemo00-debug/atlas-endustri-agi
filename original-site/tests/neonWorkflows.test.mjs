import test from 'node:test';
import assert from 'node:assert/strict';
import { loadProjectDetail,mergeById,normalizePublicWorkRequest,normalizeIncomingOffer,offerRpcArgs } from '../src/lib/neonWorkflows.js';
test('project relations are fetched only after the scoped project succeeds', async () => {
  const calls = [];
  const project = { id: 'project-1' };
  const read = (type) => async (criteria) => {
    assert.deepEqual(criteria, { project_id: project.id });
    calls.push(type);
    return [{ id: type }];
  };
  const entities = {
    Project: { get: async (id) => { assert.equal(id, project.id); calls.push('Project'); return project; } },
    WorkRequest: { filter: read('WorkRequest') },
    Offer: { filter: read('Offer') },
    Team: { filter: read('Team') },
  };
  const detail = await loadProjectDetail(entities, project.id);
  assert.equal(detail.project, project);
  assert.deepEqual(calls, ['Project', 'WorkRequest', 'Offer', 'Team']);
  assert.deepEqual(detail.offers, [{ id: 'Offer' }]);
});
test('project access or relation errors are not rendered as empty data', async () => {
  const unexpected = () => assert.fail('Relation requested before a valid project');
  const related = { WorkRequest: { filter: unexpected }, Offer: { filter: unexpected }, Team: { filter: unexpected } };
  await assert.rejects(loadProjectDetail({ ...related, Project: { get: async () => null } }, 'project-1'), /Proje doğrulanamadı/);
  for (const value of [new Error('Proje erişimi reddedildi'), new Error('Teklif servisi kapalı')]) {
    const fail = async () => { throw value; };
    const entities = value.message.startsWith('Proje')
      ? { ...related, Project: { get: fail } }
      : { Project: { get: async () => ({ id: 'project-1' }) }, WorkRequest: { filter: async () => [] }, Offer: { filter: fail }, Team: { filter: async () => [] } };
    await assert.rejects(loadProjectDetail(entities, 'project-1'), value);
  }
});
test('published job only exposes safe, explicitly mapped fields',()=>{
  const out=normalizePublicWorkRequest({id:'1',project_title:'A',trade:'Kaynakçı',headcount:3,certificates_required:['ISO 9606'],
    owner_email:'do-not-leak@invalid.test',phone:'secret',owner_auth_user_id:'private',payload:{secret:'private'}});
  assert.equal(out.id,'1');assert.equal(out.headcount,3);
  assert.equal(out.owner_email,undefined);assert.equal(out.phone,undefined);
  assert.equal(out.owner_auth_user_id,undefined);assert.equal(out.payload,undefined);
  assert.equal(out.publication_status,'approved');
});
test('own records take precedence over public duplicate',()=>{
 const values=mergeById([{id:'a',source:'private'}],[{id:'a',source:'public'},{id:'b'}]);
 assert.deepEqual(values,[{id:'a',source:'private'},{id:'b'}]);
});
test('incoming offer retains verified owner routing field',()=>{
 const row=normalizeIncomingOffer({id:'o1',payload:{status:'submitted',amount:2300},
   owner_auth_user_id:'applicant-1',request_owner_auth_user_id:'owner-2'});
 assert.equal(row.status,'submitted');
 assert.equal(row.created_by_id,'applicant-1');
 assert.equal(row.request_owner_auth_user_id,'owner-2');
});
test('offer RPC only forwards controlled fields and approved company id',()=>{
 const out=offerRpcArgs({work_request_id:'11111111-1111-1111-1111-111111111111',amount:'2900',
  applicant_name:'Örnek Usta',applicant_type:'individual',
  applicant_email:'forged@example.com',owner_email:'forged@example.com',notes:'Kaynak işi'});
 assert.equal(out.p_amount,2900);assert.equal(out.p_applicant_type,'individual');
 assert.equal(out.p_company_id,null);
 assert.equal(out.applicant_email,undefined);assert.equal(out.owner_email,undefined);
 assert.throws(()=>offerRpcArgs({...out,applicant_type:'company',work_request_id:'id',applicant_name:'X'}));
});
