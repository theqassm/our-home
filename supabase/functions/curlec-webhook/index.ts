import { createClient } from "npm:@supabase/supabase-js@2.58.0";
function reply(body,status=200){return new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json"}});}
function toHex(bytes){return Array.from(new Uint8Array(bytes)).map(b=>b.toString(16).padStart(2,"0")).join("");}
function equalSafe(a,b){if(typeof a!=="string"||typeof b!=="string"||a.length!==b.length)return false;let v=0;for(let i=0;i<a.length;i++)v|=a.charCodeAt(i)^b.charCodeAt(i);return v===0;}
async function hmac(secret,message){const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);return toHex(await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(message)));}
async function sha256(message){return toHex(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(message)));}
function isoFromUnix(value){return value?new Date(Number(value)*1000).toISOString():null;}
Deno.serve(async(req)=>{
 if(req.method!=="POST")return reply({error:"Method not allowed."},405);
 try{
  const url=Deno.env.get("SUPABASE_URL"),keys=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}"),secretKey=keys.default,webhookSecret=Deno.env.get("CURLEC_WEBHOOK_SECRET");
  if(!url||!secretKey||!webhookSecret)return reply({error:"Webhook configuration is incomplete."},500);
  const raw=await req.text(),signature=req.headers.get("X-Razorpay-Signature")||"",expected=await hmac(webhookSecret,raw);
  if(!equalSafe(expected,signature.toLowerCase()))return reply({error:"Invalid webhook signature."},401);
  const payload=JSON.parse(raw),eventType=String(payload.event||"unknown"),eventId=req.headers.get("x-razorpay-event-id")||await sha256(raw);
  const subEntity=payload.payload?.subscription?.entity||null,paymentEntity=payload.payload?.payment?.entity||null,subscriptionId=subEntity?.id||paymentEntity?.subscription_id||null;
  const safePayload={event:eventType,subscription_id:subscriptionId,subscription_status:subEntity?.status||null,payment_id:paymentEntity?.id||null,payment_amount:paymentEntity?.amount||null,payment_currency:paymentEntity?.currency||null,created_at:payload.created_at||null};
  const admin=createClient(url,secretKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:existing}=await admin.from("billing_webhook_events").select("id,processed_at").eq("provider_event_id",eventId).maybeSingle();
  if(existing?.processed_at)return reply({received:true,duplicate:true});
  if(!existing){const {error}=await admin.from("billing_webhook_events").insert({provider:"curlec",provider_event_id:eventId,event_type:eventType,payload:safePayload});if(error&&error.code!=="23505")return reply({error:"Could not record webhook event."},500);}
  if(subscriptionId){
   const {data:sub}=await admin.from("subscriptions").select("*").eq("provider_subscription_id",subscriptionId).maybeSingle();
   if(sub){
    const trialEnd=sub.trial_ends_at?Date.parse(sub.trial_ends_at):0;let status=sub.status;
    if(eventType==="subscription.authenticated")status=trialEnd>Date.now()?"trialing":"pending";
    else if(eventType==="subscription.activated")status=trialEnd>Date.now()?"trialing":"active";
    else if(eventType==="subscription.charged"||eventType==="subscription.resumed")status="active";
    else if(eventType==="subscription.pending"||eventType==="subscription.halted"||eventType==="payment.failed")status="past_due";
    else if(eventType==="subscription.paused")status="paused";
    else if(eventType==="subscription.cancelled")status="canceled";
    else if(eventType==="subscription.completed"||eventType==="subscription.expired")status="expired";
    const patch:Record<string,unknown>={status,provider_status:subEntity?.status||eventType,updated_at:new Date().toISOString()};
    if(subEntity?.current_start)patch.current_period_start=isoFromUnix(subEntity.current_start);
    if(subEntity?.current_end)patch.current_period_end=isoFromUnix(subEntity.current_end);
    if(eventType==="subscription.charged"){patch.last_payment_at=paymentEntity?.created_at?isoFromUnix(paymentEntity.created_at):new Date().toISOString();if(paymentEntity?.id)patch.provider_payment_id=paymentEntity.id;patch.cancel_at_period_end=false;}
    const {error:updateError}=await admin.from("subscriptions").update(patch).eq("household_id",sub.household_id);if(updateError)return reply({error:"Could not update the subscription from this webhook."},500);
   }
  }
  await admin.from("billing_webhook_events").update({processed_at:new Date().toISOString()}).eq("provider_event_id",eventId);
  return reply({received:true});
 }catch(_error){return reply({error:"Webhook processing failed."},500);}
});