import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "POST required" }, 405);

  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const admin = createClient(url, service, { auth: { persistSession: false } });
    const body = await req.json();
    const mode = String(body.mode || "");

    const { count, error: countErr } = await admin
      .from("employee_profiles")
      .select("user_id", { count: "exact", head: true })
      .eq("role", "super_admin");
    if (countErr) throw countErr;

    let actor: any = null;
    const auth = req.headers.get("Authorization") || "";
    if (auth.startsWith("Bearer ")) {
      const token = auth.slice(7);
      const { data, error } = await admin.auth.getUser(token);
      if (!error && data.user) {
        const { data: profile } = await admin
          .from("employee_profiles")
          .select("role,active")
          .eq("user_id", data.user.id)
          .maybeSingle();
        if (profile?.active && profile.role === "super_admin") actor = data.user;
      }
    }

    if (mode === "bootstrap") {
      if ((count || 0) > 0) return reply({ error: "Initial admin already exists" }, 409);
    } else if (!actor) {
      return reply({ error: "Super admin permission required" }, 403);
    }

    const full_name = String(body.full_name || "").trim();
    const login = String(body.login || "").trim().toLowerCase();
    const password = String(body.password || "");
    const role = mode === "bootstrap"
      ? "super_admin"
      : (body.role === "cashier" ? "cashier" : "collector");

    if (
      full_name.length < 3 ||
      !/^[a-z][a-z0-9._-]{2,30}$/.test(login) ||
      password.length < 10
    ) {
      return reply({
        error: "Ism, login (kamida 3 belgi) va kamida 10 belgili parol kiriting",
      }, 400);
    }

    const email = login + "@undiruv.local";
    const { data: existing, error: existingErr } = await admin
      .from("employee_profiles")
      .select("user_id")
      .ilike("login_name", login)
      .maybeSingle();
    if (existingErr) throw existingErr;
    if (existing) return reply({ error: "Bu login band" }, 409);

    const { data: created, error: createErr } = await admin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { full_name, login_name: login },
    });
    if (createErr) throw createErr;

    const { error: profileErr } = await admin.from("employee_profiles").insert({
      user_id: created.user.id,
      full_name,
      login_name: login,
      role,
      active: true,
    });
    if (profileErr) {
      await admin.auth.admin.deleteUser(created.user.id);
      throw profileErr;
    }

    return reply({ ok: true, user_id: created.user.id, login, role });
  } catch (e) {
    return reply({ error: e?.message || "Server error" }, 400);
  }
});