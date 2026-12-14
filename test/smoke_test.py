"""
Kedipedia – uçtan uca duman testi (smoke test)

Siteyi gerçek bir tarayıcıda (Chromium) açar; Supabase yerine bellekte çalışan
sahte bir istemci (fake-supabase.js) kullanır, dış servisleri (catfact.ninja,
TheCatAPI, MyMemory, MobileNet) sabit cevaplarla taklit eder. İnternet ve
gerçek veritabanı gerekmez, gerçek verilere dokunmaz.

Çalıştırma (proje kök dizininde):
    pip install playwright
    python -m playwright install chromium
    python test/smoke_test.py
"""
import asyncio, base64, pathlib, sys
from playwright.async_api import async_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
FAKE_SB = (ROOT / "test" / "fake-supabase.js").read_text(encoding="utf-8")
H = {"access-control-allow-origin": "*"}
JPG = b""  # test fotoğrafı, tarayıcıda çizilip doldurulur (Pillow gerekmez)
BREEDS = {"data": [
    {"breed": "Abyssinian", "country": "Ethiopia", "origin": "Natural", "coat": "Short", "pattern": "Ticked"},
    {"breed": "Maine Coon", "country": "United States", "origin": "Natural", "coat": "Long", "pattern": "All"},
    {"breed": "Persian", "country": "Iran", "origin": "Natural", "coat": "Long", "pattern": "All"},
    {"breed": "Siamese", "country": "Thailand", "origin": "Natural", "coat": "Short", "pattern": "Colorpoint"},
], "last_page": 1}

async def route(r):
    u = r.request.url
    if u.startswith(("file:", "blob:", "data:")): return await r.continue_()
    if "supabase-js" in u: return await r.fulfill(body=FAKE_SB, content_type="text/javascript")
    if "catfact.ninja/breeds" in u: return await r.fulfill(json=BREEDS, headers=H)
    if "catfact.ninja/fact" in u: return await r.fulfill(json={"fact": "Cats sleep a lot."}, headers=H)
    if "mymemory" in u: return await r.fulfill(json={"responseData": {"translatedText": "Kediler çok uyur."}}, headers=H)
    if "tfjs" in u: return await r.fulfill(body="window.tf={};", content_type="text/javascript")
    if "mobilenet" in u and u.endswith(".js"):
        return await r.fulfill(body="window.mobilenet={load:async()=>({classify:async()=>[{className:'tabby, tabby cat',probability:.8}]})};", content_type="text/javascript")
    if "/storage/v1/object/public/" in u: return await r.fulfill(body=JPG, content_type="image/jpeg")
    await r.abort()  # diğer bütün dış istekler kapalı (TheCatAPI vb.)

results = []
def check(name, ok):
    results.append((name, ok)); print(("  OK  " if ok else "  HATA") + "  " + name)

async def main():
    global JPG
    async with async_playwright() as p:
        b = await p.chromium.launch()
        ctx = await b.new_context(viewport={"width": 1280, "height": 900}, locale="tr-TR")
        await ctx.route("**/*", route)
        pg = await ctx.new_page(); errs = []
        pg.on("pageerror", lambda e: errs.append(str(e)))
        pg.on("dialog", lambda d: asyncio.ensure_future(d.accept()))
        await pg.goto((ROOT / "index.html").as_uri())
        await pg.click("#welcomeGo"); await pg.wait_for_timeout(2500)
        data_url = await pg.evaluate("""() => { const c = document.createElement('canvas'); c.width = 400; c.height = 300;
            const x = c.getContext('2d'); x.fillStyle = '#c8955f'; x.fillRect(0, 0, 400, 300);
            x.fillStyle = '#3b2a1e'; x.beginPath(); x.arc(200, 160, 90, 0, 7); x.fill(); return c.toDataURL('image/jpeg', .9); }""")
        JPG = base64.b64decode(data_url.split(",", 1)[1])

        check("Sayfa JavaScript hatası olmadan açılıyor", not errs)
        names = await pg.evaluate("[...document.querySelectorAll('#grid h3')].map(h=>h.textContent)")
        check("Ansiklopedide ırklar listeleniyor", len(names) >= 4)
        check("'Melez' kartı alfabetik yerinde (Maine Coon'dan sonra)",
              "Melez" in names and names.index("Melez") == names.index("Maine Coon") + 1)

        await pg.evaluate("document.getElementById('authDlg').showModal()")
        await pg.click("#tabReg"); await pg.fill("#uName", "deneme_kedi"); await pg.fill("#uPass", "patiler2026")
        await pg.click("#authSubmit"); await pg.wait_for_timeout(800)
        await pg.evaluate("document.querySelectorAll('dialog[open]').forEach(d=>d.close())")
        check("Kullanıcı adı ve şifreyle üye olunabiliyor", await pg.evaluate("window.__fake.db.profiles.length") == 1)

        await pg.set_input_files("#photoIn", {"name": "kedi.jpg", "mimeType": "image/jpeg", "buffer": JPG}); await pg.wait_for_timeout(1500)
        await pg.select_option("#breedSel", "melez:Tekir"); await pg.check("#lostIn")
        check("Kayıp işaretlenince il seçimi çıkıyor", await pg.is_visible("#citySel"))
        await pg.fill("#lostName", "Pamuk"); await pg.fill("#lostWhere", "Tepebaşı, Hoşnudiye")
        await pg.click("#shareBtn"); await pg.wait_for_timeout(400)
        check("İl seçilmeden kayıp ilanı verilemiyor", await pg.evaluate("window.__fake.db.photos.length") == 0 and "ili seç" in await pg.inner_text("#shareMsg"))
        await pg.select_option("#citySel", "Eskişehir")
        await pg.fill("#caption", "Test ilanı"); await pg.click("#shareBtn"); await pg.wait_for_timeout(1500)
        row = await pg.evaluate("window.__fake.db.photos[0] || null")
        check("Kayıp kedi ilanı il bilgisiyle kaydediliyor", bool(row) and row.get("lost") is True and row.get("breed_id") == "melez" and row.get("city") == "Eskişehir")
        lost_text = await pg.inner_text("#lostFeed")
        check("İlan 'Kayıp kediler' listesinde il ile görünüyor", "Pamuk" in lost_text and "Eskişehir" in lost_text)

        await pg.set_input_files("#photoIn", {"name": "kedi2.jpg", "mimeType": "image/jpeg", "buffer": JPG}); await pg.wait_for_timeout(1500)
        await pg.select_option("#breedSel", "melez:Tekir"); await pg.check("#adoptIn")
        check("Sahiplendirmede de il seçimi çıkıyor", await pg.is_visible("#citySel"))
        await pg.select_option("#citySel", "İzmir"); await pg.fill("#caption", "Yuva arıyor"); await pg.click("#shareBtn"); await pg.wait_for_timeout(1500)
        check("Sahiplendirme ilanı il bilgisiyle kaydediliyor", await pg.evaluate("window.__fake.db.photos.some(r => r.adopt && r.city === 'İzmir')"))
        check("İl, 'Yuva arayanlar' listesinde görünüyor", "İzmir" in await pg.inner_text("#adoptFeed"))

        mine = pg.locator("#feed .post", has_text="@deneme_kedi").first
        await mine.locator(".pawbtn").click(); await pg.wait_for_timeout(400)
        check("Pati bırakılabiliyor", await pg.evaluate("window.__fake.db.paws.length") == 1)

        await pg.fill("#q", "melez"); await pg.wait_for_timeout(300)
        await pg.click(".mixcard .open"); await pg.wait_for_timeout(1200)
        check("Melez sayfasında topluluk fotoğrafı görünüyor",
              "Test ilanı" in await pg.inner_text("#dPhotos") or "deneme_kedi" in await pg.inner_text("#dPhotos"))
        check("Test boyunca JavaScript hatası oluşmadı", not errs)
        if errs: print("    ", errs[:3])
        await b.close()
    failed = [n for n, ok in results if not ok]
    print(f"\n{len(results) - len(failed)}/{len(results)} kontrol geçti.")
    sys.exit(1 if failed else 0)

asyncio.run(main())
