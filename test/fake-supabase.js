// Bellekte çalışan sahte Supabase istemcisi (sadece test için)
(function () {
  const db = { profiles: [], photos: [], comments: [], users: [], feedback: [], paws: [], feed_points: [], mock_paws: [], messages: [], blocks: [] }; let nextId = 1, me = null; const files = {};
  window.__fake = { db, files };
  const err = m => ({ data: null, error: { message: m } });
  function Q(table) {
    let cols = "", rows = null, filters = [], ord = null, lim = null, op = "select", payload = null, wantRows = false, single = false;
    const q = {
      select(c) { if (op !== "select") wantRows = true; else cols = c || ""; return q; },
      eq(k, v) { if (k === "adopt") filters.adoptFilter = true; filters.push(r => r[k] === v); return q; },
      lt(k, v) { filters.push(r => r[k] < v); return q; },
      is(k, v) { filters.push(r => (r[k] ?? null) === v); return q; },
      in(k, arr) { filters.push(r => arr.includes(r[k])); return q; },
      update(o) { op = "update"; payload = o; return q; },
      order(k, o) { ord = [k, o.ascending]; return q; },
      limit(n) { lim = n; return q; },
      maybeSingle() { single = true; return q; },
      insert(r) { op = "insert"; payload = r; return q; },
      delete() { op = "delete"; return q; },
      then(res, rej) { return Promise.resolve(run()).then(res, rej); }
    };
    function run() {
      if (table === "photo_counts") { const c = {}; db.photos.forEach(p => c[p.breed_id] = (c[p.breed_id] || 0) + 1); return { data: Object.entries(c).map(([breed_id, n]) => ({ breed_id, n })), error: null }; }
      if (window.__fake.missing && window.__fake.missing.includes(table)) return err(`relation "public.${table}" does not exist`);
      if (window.__fake.missing && window.__fake.missing.includes("city") && table === "photos" && (/city/.test(cols) || (payload && "city" in payload))) return err("column photos.city does not exist");
      if (window.__fake.missing && window.__fake.missing.includes("adopt") && table === "photos" && (/adopt/.test(cols) || (payload && "adopt" in payload) || filters.adoptFilter)) return err("column photos.adopt does not exist");
      if (table === "mock_paw_counts") {
        const c = {}; db.mock_paws.forEach(r => c[r.mock_ref] = (c[r.mock_ref] || 0) + 1);
        return { data: Object.entries(c).map(([mock_ref, n]) => ({ mock_ref, n })).filter(r => filters.every(f => f(r))), error: null };
      }
      if (table === "paw_counts" || table === "weekly_top") {
        const week = Date.now() - 7 * 864e5, c = {};
        db.paws.filter(r => table === "paw_counts" || Date.parse(r.created_at) > week).forEach(r => c[r.photo_id] = (c[r.photo_id] || 0) + 1);
        let rows = Object.entries(c).map(([photo_id, n]) => ({ photo_id: Number(photo_id), n })).filter(r => filters.every(f => f(r)));
        if (table === "weekly_top") rows = rows.sort((a, b) => b.n - a.n || b.photo_id - a.photo_id).slice(0, 1);
        return { data: single ? rows[0] || null : rows, error: null };
      }
      const t = db[table];
      if (op === "update") {
        const admin = me && db.profiles.find(p => p.id === me.id)?.is_admin;
        const ok = t.filter(r => filters.every(f => f(r))).filter(r => me && (table === "messages" ? r.receiver_id === me.id : (r.user_id === me.id || admin)));
        ok.forEach(r => Object.assign(r, payload)); return { data: ok.map(r => ({ id: r.id })), error: null };
      }
      if (op === "insert") {
        if (!me && table !== "feedback") return err("new row violates row-level security policy");
        if (table === "comments" && payload.body.trim().length < 2) return err("violates check constraint");
        if (table === "photos" && !payload.path.startsWith(me.id + "/")) return err("new row violates row-level security policy");
        if (table === "messages" && (payload.sender_id && payload.sender_id !== me.id || db.blocks.some(b => (b.blocker_id === me.id && b.blocked_id === payload.receiver_id) || (b.blocker_id === payload.receiver_id && b.blocked_id === me.id)))) return err("new row violates row-level security policy for table \"messages\"");
        if (table === "messages") { const rec = { ...payload, id: nextId++, sender_id: me.id, read_at: null, created_at: new Date().toISOString() }; t.push(rec); return { data: wantRows ? [{ id: rec.id }] : null, error: null }; }
        if (table === "blocks") { t.push({ ...payload, blocker_id: me.id, created_at: new Date().toISOString() }); return { data: null, error: null }; }
        if (table === "mock_paws" && db.mock_paws.some(r => r.mock_ref === payload.mock_ref && r.user_id === me.id)) return { data: null, error: { code: "23505", message: "duplicate key value violates unique constraint" } };
        if (table === "paws" && db.paws.some(r => r.photo_id === payload.photo_id && r.user_id === me.id)) return { data: null, error: { code: "23505", message: "duplicate key value violates unique constraint" } };
        if (table === "photos" && payload.adopt === undefined) payload.adopt = false;
        const rec = { ...payload, id: nextId++, user_id: me ? me.id : null, created_at: new Date().toISOString() }; t.push(rec); return { data: wantRows ? [{ id: rec.id }] : null, error: null };
      }
      let out = t.filter(r => filters.every(f => f(r)));
      if (table === "messages") out = out.filter(r => me && (r.sender_id === me.id || r.receiver_id === me.id));
      if (table === "blocks") out = out.filter(r => me && r.blocker_id === me.id);
      if (op === "delete") {
        const admin = me && db.profiles.find(p => p.id === me.id)?.is_admin;
        const ok = out.filter(r => me && (r.user_id === me.id || r.blocker_id === me.id || admin));
        ok.forEach(r => t.splice(t.indexOf(r), 1)); return { data: ok.map(r => ({ id: r.id })), error: null };
      }
      if (ord) out = out.slice().sort((a, b) => (a[ord[0]] < b[ord[0]] ? -1 : 1) * (ord[1] ? 1 : -1));
      if (lim) out = out.slice(0, lim);
      const un = id => ({ username: db.profiles.find(p => p.id === id)?.username });
      out = out.map(r => ({ ...r, profiles: un(r.user_id), ...(table === "messages" ? { sender: un(r.sender_id), receiver: un(r.receiver_id) } : {}) }));
      return { data: single ? out[0] || null : out, error: null };
    }
    return q;
  }
  const codes = {}; window.__fake.codes = codes;
  window.supabase = { createClient: () => ({
    from: Q,
    async rpc(name, args) {
      if (name === "has_recovery_code") return { data: !!(me && codes[me.id]), error: null };
      if (name === "set_recovery_code") { if (!me) return err("permission denied"); if (!/^[0-9]{6}$/.test(args.code)) return err("Geçersiz kurtarma kodu."); codes[me.id] = args.code; return { data: true, error: null }; }
      if (name === "reset_password_with_code") {
        if (args.p_new_password.length < 8) return { data: "short", error: null };
        const prof = db.profiles.find(p => p.username.toLowerCase() === args.p_username.toLowerCase());
        if (!prof || codes[prof.id] !== args.p_code.replace(/\D/g,"")) return { data: "wrong", error: null };
        db.users.find(u => u.id === prof.id).password = args.p_new_password; delete codes[prof.id];
        return { data: "ok", error: null };
      }
      return err("unknown rpc");
    },
    auth: {
      async getSession() { return { data: { session: me ? { user: me } : null } }; },
      onAuthStateChange() { return { data: { subscription: { unsubscribe() {} } } }; },
      async signUp({ email, password, options }) {
        if (db.users.find(u => u.email === email)) return err("User already registered");
        if (!/^[A-Za-z0-9_.]{3,20}$/.test(options.data.username)) return err("Database error saving new user");
        const u = { id: "u" + nextId++, email, password, user_metadata: options.data };
        db.users.push(u); db.profiles.push({ id: u.id, username: options.data.username, is_admin: false }); me = u;
        return { data: { user: u, session: { user: u } }, error: null };
      },
      async signInWithPassword({ email, password }) {
        const u = db.users.find(u => u.email === email && u.password === password);
        if (!u) return err("Invalid login credentials"); me = u; return { data: { user: u, session: { user: u } }, error: null };
      },
      async signOut() { me = null; return { error: null }; }
    },
    storage: { from: () => ({
      async upload(path, blob) { if (!me || !path.startsWith(me.id + "/")) return err("new row violates row-level security policy"); files[path] = blob.size; return { data: { path }, error: null }; },
      async remove(paths) { paths.forEach(p => delete files[p]); return { data: [], error: null }; }
    }) }
  }) };
})();
