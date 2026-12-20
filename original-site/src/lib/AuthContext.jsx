import React, { createContext, useContext, useState, useEffect, useCallback, useRef } from 'react';
import { neonAuth } from '@/lib/neonAuthClient';
import { base44 } from '@/api/base44Client';
import { queryClientInstance } from '@/lib/query-client';
import { sessionUser,sessionEpoch } from '@/lib/sessionIdentity';

const Context=createContext(null);
export function AuthProvider({children}){
 const [user,setUser]=useState(null),[isLoadingAuth,setLoading]=useState(true),[authChecked,setChecked]=useState(false),[authError,setError]=useState(null);
 const epoch=useRef(null);
 if(!epoch.current)epoch.current=sessionEpoch();
 const currentUser=useRef(null);
 const publish=(member,error)=>{
  if(currentUser.current?.id!==member?.id||currentUser.current?.role!==member?.role){
   void queryClientInstance.cancelQueries();
   queryClientInstance.clear();
  }
  currentUser.current=member;setUser(member);setError(error);
 };
 const checkUserAuth=useCallback(async()=>{
  const generation=epoch.current.start();
  if(generation===null)return null;
  const live=()=>epoch.current.current(generation);
  setLoading(true);
  try{
   if(!neonAuth){if(live())publish(null,{type:'unconfigured',message:'Kimlik doğrulama bağlantısı yapılandırılmamış.'});return null;}
   const candidate=sessionUser(await neonAuth.getSession());
   if(!live())return null;
   if(!candidate){publish(null,null);return null;}
   let verifiedRole='member';
   try{
    const result=await base44.functions.invoke('currentMemberRole',{userId:candidate.id});
    verifiedRole=result?.role==='admin'?'admin':'member';
   }catch{verifiedRole='member';}
   // Role and UI must belong to the same current verified session.
   const latest=sessionUser(await neonAuth.getSession());
   if(!live())return null;
   if(!latest||latest.id!==candidate.id){publish(null,{type:'temporary_failure',message:'Oturum değişti; yeniden giriş yapın.'});return null;}
   const member={id:latest.id,email:latest.email||'',full_name:latest.name||latest.email||'Atlas üyesi',role:verifiedRole};
   publish(member,null);return member;
  }catch{
   if(live())publish(null,{type:'temporary_failure',message:'Oturum doğrulanamadı. Bağlantıyı kontrol edin.'});
   return null;
  }finally{if(live()){setLoading(false);setChecked(true);}}
 },[]);
 useEffect(()=>{void checkUserAuth();},[checkUserAuth]);
 const logout=useCallback(async()=>{
  const generation=epoch.current.beginLogout();
  setLoading(true);publish(null,null);
  try{if(neonAuth)await neonAuth.signOut();}
  finally{
   if(epoch.current.endLogout(generation)){setLoading(false);setChecked(true);window.location.hash='#/login';}
  }
 },[]);
 const navigateToLogin=useCallback(()=>{window.location.hash='#/login';},[]);
 return <Context.Provider value={{user,isAuthenticated:Boolean(user),isLoadingAuth,isLoadingPublicSettings:false,authChecked,authError,appPublicSettings:{},checkUserAuth,checkAppState:checkUserAuth,logout,navigateToLogin}}>{children}</Context.Provider>;
}
export const useAuth=()=>useContext(Context);
