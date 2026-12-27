import { describe, expect, it, vi } from 'vitest';
import { createHash } from 'node:crypto';
import { validateNotes, fetchPlayerNotes } from './playerReleaseNotes.mjs';
const sha='a'.repeat(40);
const rows=[{id:'one',kind:'new',text:'Nueva jornada'},{id:'two',kind:'fix',text:'Guardado más claro'}];
const value={schema:1,source_sha:sha,entries:rows};
const raw=JSON.stringify(value);
const receipt={sha256:createHash('sha256').update(raw).digest('hex'),bytes:Buffer.byteLength(raw)};
describe('informational player notes',()=>{
 it('rejects stale source, duplicate ID and markup',()=>{
  expect(validateNotes(value,sha)).toEqual(rows);
  for(const v of [{...value,source_sha:'b'.repeat(40)},{...value,entries:[rows[0],rows[0]]},{...value,entries:[{...rows[0],text:'<b>HTML</b>'}]}])expect(()=>validateNotes(v,sha)).toThrow();
 });
 it('filters known IDs and fails quiet for invalid private notes',async()=>{
  const signal=new AbortController().signal;
  try{
   vi.stubGlobal('fetch',vi.fn(async()=>new Response(raw,{headers:{'content-type':'application/json'}})));
   expect(await fetchPlayerNotes(receipt,sha,'/release-notes.json',signal,['one'])).toEqual([rows[1]]);
   expect(await fetchPlayerNotes({...receipt,sha256:'f'.repeat(64)},sha,'/release-notes.json',signal)).toEqual([]);
   expect(await fetchPlayerNotes({...receipt,bytes:2},sha,'/release-notes.json',signal)).toEqual([]);
   expect(await fetchPlayerNotes(receipt,'b'.repeat(40),'/release-notes.json',signal)).toEqual([]);
   vi.stubGlobal('fetch',vi.fn(async()=>new Response('',{status:401})));
   expect(await fetchPlayerNotes(receipt,sha,'/release-notes.json',signal)).toEqual([]);
  }finally{vi.unstubAllGlobals();}
 });
});
