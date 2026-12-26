import { createClient } from "npm:@supabase/supabase-js@2.58.0";
const cors={"Access-Control-Allow-Origin":"https://theqassm.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
function reply(body,status=200){return new Response(JSON.stringify(body),{status,headers:cors});}
function apiAuth(key,secret){return "Basic "+btoa(key+":"+secret);}
Deno.serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed."},405);
 try{
  const url=Deno.env.get("SUPABASE_URL"),keys=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}"),secretKey=(keys.default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")),keyId=Deno.env.get("CURLEC_KEY_ID"),keySecret=Deno.env.get("CURLEC_KEY_SECRET");
  if(!url||!secretKey)return reply({error:"Server configuration is incomplete."},500);
  if(!keyId||!keySecret)return reply({error:"Curlec credentials have not been configured yet."},503);
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\\s+/i,"");if(!token)return reply({error:"Please sign in again."},401);
  const admin=createClient(url,secretKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:userData,error:userError}=await admin.auth.getUser(token);if(userError||!userData?.user)return reply({error:"Your session has expired. Please sign in again."},401);
  const body=await req.json(),householdId=String(body.household_id||""),cancelAtPeriodEnd=body.cancel_at_period_end!==false;
  if(!householdId)return reply({error:"Workspace is required."},400);
  const {data:member}=await admin.from("household_members").select("household_id").eq("household_id",householdId).eq("user_id",userData.user.id).maybeSingle();if(!member)return reply({error:"You do not have access to this workspace."},403);
  const {data:sub}=await admin.from("subscriptions").select("*").eq("household_id",householdId).maybeSingle();if(!sub?.provider_subscription_id)return reply({error:"No Curlec subscription is linked to this workspace."},404);
  const response=await fetch("https://api.razorpay.com/v1/subscriptions/"+encodeURIComponent(sub.provider_subscription_id)+"/cancel",{method:"POST",headers:{"Authorization":apiAuth(keyId,keySecret),"Content-Type":"application/json"},body:JSON.stringify({cancel_at_cycle_end:cancelAtPeriodEnd})});
  const provider=await response.json();if(!response.ok)return reply({error:provider?.error?.description||"Curlec could not cancel the subscription."},502);
  await admin.from("subscriptions").update({cancel_at_period_end:cancelAtPeriodEnd,provider_status:provider.status||"cancelled",status:cancelAtPeriodEnd?sub.status:"canceled",updated_at:new Date().toISOString()}).eq("household_id",householdId);
  return reply({cancel_requested:true,cancel_at_period_end:cancelAtPeriodEnd,provider_status:provider.status||null});
 }catch(_error){return reply({error:"Unable to cancel this subscription right now."},500);}
});