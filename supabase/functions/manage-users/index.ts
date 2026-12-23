import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!serviceRoleKey) return new Response("Server configuration missing", { status: 500 });

  const callerToken = req.headers.get("Authorization")?.replace("Bearer ", "");
  const caller = createClient(supabaseUrl, serviceRoleKey);
  const callerAuth = createClient(supabaseUrl, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: `Bearer ${callerToken}` } },
  });
  const { data: callerData } = await callerAuth.auth.getUser();
  if (!callerData.user) return new Response("Unauthorized", { status: 401 });

  const { data: profile } = await caller.from("profiles").select("role, company_id").eq("id", callerData.user.id).single();
  if (profile?.role !== "owner") return new Response("Forbidden", { status: 403 });

  const body = await req.json();
  if (body.action === "invite") {
    const { data, error } = await caller.auth.admin.inviteUserByEmail(body.email, {
      data: { full_name: body.full_name, company_id: profile.company_id, team_id: body.team_id, role: body.role },
    });
    if (error) return Response.json({ error: error.message }, { status: 400 });
    const { error: pErr } = await caller.from("profiles").insert({ id: data.user.id, company_id: profile.company_id, team_id: body.team_id || null, full_name: body.full_name || body.email, role: body.role || "executive" });
    if (pErr) {
      await caller.auth.admin.deleteUser(data.user.id);
      return Response.json({ error: pErr.message }, { status: 400 });
    }
    return Response.json({ user: data.user });
  }
  if (body.action === "update" || body.action === "deactivate") {
    const updates: Record<string, unknown> = {};
    if (body.full_name) updates.full_name = body.full_name;
    if (body.role) updates.role = body.role;
    if (body.team_id) updates.team_id = body.team_id;
    if (body.action === "deactivate") updates.active = false;
    const { error } = await caller.from("profiles").update(updates).eq("id", body.user_id).eq("company_id", profile.company_id);
    if (error) return Response.json({ error: error.message }, { status: 400 });
    if (body.action === "deactivate") await caller.auth.admin.updateUserById(body.user_id, { ban_duration: "876000h" });
    return Response.json({ ok: true });
  }
  return Response.json({ error: "Unknown action" }, { status: 400 });
});
