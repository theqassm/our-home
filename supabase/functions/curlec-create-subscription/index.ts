import { createClient } from "npm:@supabase/supabase-js@2.58.0";
const cors={"Access-Control-Allow-Origin":"https://theqassm.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const prices={premium:{weekly:490,monthly:990,yearly:9900},couple:{weekly:690,monthly:1690,yearly:16900},family:{weekly:890,monthly:2290,yearly:22900}};
const labels={premium:"Premium",couple:"Couple",family:"Family"};
function reply(body,status=200){return new Response(JSON.stringify(body),{status,headers:cors});}
function apiAuth(key,secret){return "Basic "+btoa(key+":"+secret);}
Deno.serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return reply({error:"Method not allowed."},405);
 try{
  const url=Deno.env.get("SUPABASE_URL"),keys=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}"),secretKey=(keys.default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"));
  const keyId=Deno.env.get("CURLEC_KEY_ID"),keySecret=Deno.env.get("CURLEC_KEY_SECRET");
  if(!url||!secretKey)return reply({error:"Server configuration is incomplete."},500);
  if(!keyId||!keySecret)return reply({error:"Curlec test credentials have not been configured yet."},503);
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\\s+/i,"");
  if(!token)return reply({error:"Please sign in again."},401);
  const admin=createClient(url,secretKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:userResult,error:userError}=await admin.auth.getUser(token),user=userResult?.user;
  if(userError||!user)return reply({error:"Your session has expired. Please sign in again."},401);
  const body=await req.json(),householdId=String(body.household_id||""),plan=String(body.plan||""),interval=String(body.billing_interval||"");
  if(!householdId||!Object.hasOwn(prices,plan)||!["weekly","monthly","yearly"].includes(interval))return reply({error:"Choose a valid workspace, plan and billing interval."},400);
  const {data:member}=await admin.from("household_members").select("household_id").eq("household_id",householdId).eq("user_id",user.id).maybeSingle();
  if(!member)return reply({error:"You do not have access to this workspace."},403);
  const {data:sub,error:subError}=await admin.from("subscriptions").select("*").eq("household_id",householdId).maybeSingle();
  if(subError||!sub)return reply({error:"Subscription record not found for this workspace."},404);
  if(sub.is_comped)return reply({error:"This workspace already has complimentary founder access."},409);
  if(sub.provider_subscription_id&&["trialing","pending","active","past_due","paused"].includes(sub.status)){
   if(sub.provider_status==="created"){if(sub.plan!==plan||sub.billing_interval!==interval)return reply({error:"Finish or cancel your existing checkout before changing plans."},409);return reply({key_id:keyId,subscription_id:sub.provider_subscription_id,plan:sub.plan,billing_interval:sub.billing_interval,amount_sen:prices[sub.plan]?.[sub.billing_interval]||prices[plan][interval],currency:"MYR",trial_ends_at:sub.trial_ends_at||null});}
   if(sub.provider_status==="authenticated")return reply({error:"Your payment method is already authorised. Billing will begin on the scheduled date."},409);
   return reply({error:"A subscription is already linked to this workspace. Manage or cancel it before starting another."},409);
  }
  const amount=prices[plan][interval];
  let {data:billingPlan}=await admin.from("billing_plans").select("*").eq("plan",plan).eq("billing_interval",interval).maybeSingle();
  if(!billingPlan){
   const planResponse=await fetch("https://api.razorpay.com/v1/plans",{method:"POST",headers:{"Authorization":apiAuth(keyId,keySecret),"Content-Type":"application/json"},body:JSON.stringify({period:interval,interval:1,item:{name:"Our Home "+labels[plan]+" ("+interval+")",amount:amount,currency:"MYR",description:labels[plan]+" plan for Our Home"},notes:{product:"Our Home",tier:plan,billing_interval:interval}})});
   const planData=await planResponse.json();
   if(!planResponse.ok||!planData.id)return reply({error:planData?.error?.description||"Curlec could not create the billing plan."},502);
   const {data:savedPlan,error:saveError}=await admin.from("billing_plans").insert({plan,billing_interval:interval,amount_sen:amount,currency:"MYR",provider:"curlec",provider_plan_id:planData.id}).select().single();
   if(saveError){const {data:raced}=await admin.from("billing_plans").select("*").eq("plan",plan).eq("billing_interval",interval).maybeSingle();if(!raced)return reply({error:"Could not save the billing plan. Please retry."},500);billingPlan=raced;}else billingPlan=savedPlan;
  }
  const trialEndMs=sub.trial_ends_at?Date.parse(sub.trial_ends_at):0,hasTrialTime=trialEndMs>Date.now()+60000;
  const totalCount=interval==="weekly"?5200:interval==="monthly"?1200:100;
  const requestBody={plan_id:billingPlan.provider_plan_id,total_count:totalCount,quantity:1,customer_notify:true,notes:{product:"Our Home",household_id:householdId,user_id:user.id,plan:plan,billing_interval:interval}};
  if(hasTrialTime)requestBody.start_at=Math.floor(trialEndMs/1000);
  const response=await fetch("https://api.razorpay.com/v1/subscriptions",{method:"POST",headers:{"Authorization":apiAuth(keyId,keySecret),"Content-Type":"application/json"},body:JSON.stringify(requestBody)});
  const providerSub=await response.json();
  if(!response.ok||!providerSub.id)return reply({error:providerSub?.error?.description||"Curlec could not start this subscription."},502);
  const {error:updateError}=await admin.from("subscriptions").update({plan,billing_interval:interval,provider:"curlec",provider_plan_id:billingPlan.provider_plan_id,provider_subscription_id:providerSub.id,provider_status:providerSub.status||"created",status:hasTrialTime?"trialing":"pending",cancel_at_period_end:false,updated_at:new Date().toISOString()}).eq("household_id",householdId);
  if(updateError)return reply({error:"The payment subscription was created, but the workspace record could not be updated. Contact support before retrying."},500);
  return reply({key_id:keyId,subscription_id:providerSub.id,plan,billing_interval:interval,amount_sen:amount,currency:"MYR",trial_ends_at:hasTrialTime?sub.trial_ends_at:null,checkout_url:providerSub.short_url||null});
 }catch(_error){return reply({error:"Unable to start checkout. Please try again later."},500);}
});