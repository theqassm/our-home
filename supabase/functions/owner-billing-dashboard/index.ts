import { createClient } from "npm:@supabase/supabase-js@2.58.0";
const cors={"Access-Control-Allow-Origin":"https://theqassm.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"GET, OPTIONS","Content-Type":"application/json"};
function reply(body,status=200){return new Response(JSON.stringify(body),{status,headers:cors});}
const prices={premium:{weekly:4.90,monthly:9.90,yearly:99},couple:{weekly:6.90,monthly:16.90,yearly:169},family:{weekly:8.90,monthly:22.90,yearly:229}};
function mrr(sub){if(sub.status!=="active"||sub.is_comped)return 0;const p=prices[sub.plan]?.[sub.billing_interval];if(!p)return 0;return sub.billing_interval==="weekly"?p*52/12:sub.billing_interval==="yearly"?p/12:p;}
Deno.serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="GET")return reply({error:"Method not allowed."},405);
 try{
  const url=Deno.env.get("SUPABASE_URL"),keys=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}");if(!url||!(keys.default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")))return reply({error:"Server configuration is incomplete."},500);
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\\s+/i,"");if(!token)return reply({error:"Please sign in."},401);
  const admin=createClient(url,(keys.default||Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")),{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:userData,error:userError}=await admin.auth.getUser(token);if(userError||!userData?.user)return reply({error:"Session expired."},401);
  const {data:adminRow}=await admin.from("platform_admins").select("user_id").eq("user_id",userData.user.id).maybeSingle();if(!adminRow)return reply({error:"Owner access only."},403);
  const [profileCount,householdCount,subsResult,eventsResult]=await Promise.all([
   admin.from("profiles").select("id",{count:"exact",head:true}),
   admin.from("households").select("id",{count:"exact",head:true}),
   admin.from("subscriptions").select("*").order("created_at",{ascending:false}).limit(250),
   admin.from("billing_webhook_events").select("provider_event_id",{count:"exact",head:true}).eq("event_type","subscription.charged")
  ]);
  const subs=subsResult.data||[],now=Date.now(),week=now+7*86400000;
  const {data:households}=await admin.from("households").select("id,name");
  const {data:members}=await admin.from("household_members").select("household_id,user_id");
  const {data:profiles}=await admin.from("profiles").select("id,display_name,person");
  const hmap=Object.fromEntries((households||[]).map(h=>[h.id,h.name])),pmap=Object.fromEntries((profiles||[]).map(p=>[p.id,p.display_name||p.person]));
  const trials=subs.filter(s=>s.status==="trialing"&&s.trial_ends_at&&Date.parse(s.trial_ends_at)>now);
  const rows=subs.map(s=>({household_id:s.household_id,household_name:hmap[s.household_id]||"Workspace",members:(members||[]).filter(m=>m.household_id===s.household_id).map(m=>pmap[m.user_id]).filter(Boolean),plan:s.plan,status:s.status,billing_interval:s.billing_interval,is_comped:!!s.is_comped,trial_ends_at:s.trial_ends_at,last_payment_at:s.last_payment_at,cancel_at_period_end:!!s.cancel_at_period_end}));
  const paid=subs.filter(s=>s.status==="active"&&!s.is_comped);
  return reply({stats:{total_users:profileCount.count||0,total_workspaces:householdCount.count||0,active_paid:paid.length,active_trials:trials.length,trials_ending_7_days:trials.filter(s=>Date.parse(s.trial_ends_at)<=week).length,past_due:subs.filter(s=>s.status==="past_due").length,comped_workspaces:subs.filter(s=>s.is_comped).length,charged_webhook_events:eventsResult.count||0,estimated_mrr_myr:Number(paid.reduce((sum,s)=>sum+mrr(s),0).toFixed(2))},subscriptions:rows});
 }catch(_error){return reply({error:"Unable to load the owner dashboard."},500);}
});