import { createClient } from "npm:@supabase/supabase-js@2.58.0";
const cors={"Access-Control-Allow-Origin":"https://theqassm.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
function reply(body,status=200){return new Response(JSON.stringify(body),{status,headers:cors});}
function toHex(bytes){return Array.from(new Uint8Array(bytes)).map(b=>b.toString(16).padStart(2,"0")).join("");}
function equalSafe(a,b){if(typeof a!=="string"||typeof b!=="string"||a.length!==b.length)return false;let v=0;for(let i=0;i<a.length;i++)v|=a.charCodeAt(i)^b.charCodeAt(i);return v===0;}
async function hmac(secret,message){const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);return toHex(await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(message)));}
Deno.serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed."},405);
 try{
  const url=Deno.env.get("SUPABASE_URL"),keys=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}"),secretKey=(keys.default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")),curlecSecret=Deno.env.get("CURLEC_KEY_SECRET");
  if(!url||!secretKey)return reply({error:"Server configuration is incomplete."},500);
  if(!curlecSecret)return reply({error:"Curlec credentials have not been configured yet."},503);
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\\s+/i,"");if(!token)return reply({error:"Please sign in again."},401);
  const admin=createClient(url,secretKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:userData,error:userError}=await admin.auth.getUser(token);if(userError||!userData?.user)return reply({error:"Your session has expired. Please sign in again."},401);
  const body=await req.json(),paymentId=String(body.razorpay_payment_id||""),subscriptionId=String(body.razorpay_subscription_id||""),signature=String(body.razorpay_signature||"");
  if(!paymentId||!subscriptionId||!signature)return reply({error:"Payment confirmation details are incomplete."},400);
  const expected=await hmac(curlecSecret,paymentId+"|"+subscriptionId);if(!equalSafe(expected,signature.toLowerCase()))return reply({error:"Payment verification failed."},400);
  const {data:sub}=await admin.from("subscriptions").select("*").eq("provider_subscription_id",subscriptionId).maybeSingle();if(!sub)return reply({error:"We could not match this payment to a workspace."},404);
  const {data:member}=await admin.from("household_members").select("household_id").eq("household_id",sub.household_id).eq("user_id",userData.user.id).maybeSingle();if(!member)return reply({error:"You do not have access to this workspace."},403);
  const trialEndMs=sub.trial_ends_at?Date.parse(sub.trial_ends_at):0,status=trialEndMs>Date.now()+60000?"trialing":"pending";
  const {error:updateError}=await admin.from("subscriptions").update({provider_payment_id:paymentId,provider_status:"authenticated",status,updated_at:new Date().toISOString()}).eq("household_id",sub.household_id);
  if(updateError)return reply({error:"The payment was verified, but the workspace status could not be updated. Contact support."},500);
  return reply({verified:true,status,trial_ends_at:sub.trial_ends_at||null});
 }catch(_error){return reply({error:"Unable to verify checkout. Please contact support if you completed the payment step."},500);}
});