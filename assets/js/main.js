/* Faiz Qureshi — Portfolio scripts */
(function () {
  "use strict";

  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];

  /* ---------- Mobile nav ---------- */
  const nav = $("#nav");
  const toggle = $("#nav-toggle");
  if (nav && toggle) {
    const setOpen = (open) => {
      nav.classList.toggle("open", open);
      toggle.setAttribute("aria-expanded", String(open));
      toggle.innerHTML = open ? '<i class="bx bx-x"></i>' : '<i class="bx bx-menu"></i>';
    };
    toggle.addEventListener("click", () => setOpen(!nav.classList.contains("open")));
    $$(".nav-links a", nav).forEach((a) => a.addEventListener("click", () => setOpen(false)));
  }

  /* ---------- Scroll-spy: highlight the current section in the nav ---------- */
  const links = $$('.nav-links a[href^="#"]');
  const sections = links.map((a) => $(a.getAttribute("href"))).filter(Boolean);
  if (sections.length && "IntersectionObserver" in window) {
    const spy = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          links.forEach((a) =>
            a.classList.toggle("active", a.getAttribute("href") === "#" + entry.target.id)
          );
        });
      },
      { rootMargin: "-45% 0px -50% 0px" }
    );
    sections.forEach((s) => spy.observe(s));
  }

  /* ---------- Back to top ---------- */
  const toTop = $("#to-top");
  if (toTop) {
    const onScroll = () => toTop.classList.toggle("show", window.scrollY > 500);
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
  }

  /* ---------- Liquid-glass sheen follows the pointer ---------- */
  const finePointer = window.matchMedia("(hover: hover) and (pointer: fine)").matches;
  if (finePointer) {
    document.addEventListener(
      "pointermove",
      (e) => {
        const el = e.target.closest && e.target.closest(".glass");
        if (!el) return;
        const r = el.getBoundingClientRect();
        el.style.setProperty("--mx", e.clientX - r.left + "px");
        el.style.setProperty("--my", e.clientY - r.top + "px");
      },
      { passive: true }
    );
  }

  /* ---------- Typed roles ---------- */
  const typedEl = $(".typed");
  if (typedEl && window.Typed) {
    new Typed(".typed", {
      strings: typedEl.dataset.typedItems.split(","),
      loop: true,
      typeSpeed: 60,
      backSpeed: 30,
      backDelay: 2200,
    });
  }

  /* ---------- Project filters ---------- */
  const filterBtns = $$(".filters button");
  const projects = $$("#project-grid .project");
  filterBtns.forEach((btn) =>
    btn.addEventListener("click", () => {
      const f = btn.dataset.filter;
      filterBtns.forEach((b) => {
        const on = b === btn;
        b.classList.toggle("active", on);
        b.setAttribute("aria-selected", String(on));
      });
      projects.forEach((p) => p.classList.toggle("hide", f !== "*" && p.dataset.cat !== f));
      if (window.AOS) AOS.refresh();
    })
  );

  /* ---------- Contact form ----------
     1. Saves the enquiry in Salesforce (Portfolio_Inquiry__c via Apex REST), where a
        Flow sets priority, creates a follow-up task and emails me.
     2. If Salesforce can't be reached, falls back to Formcarry (email). */
  const form = $("#contact-form");
  const status = $("#form-status");
  if (form && window.fetch && window.FormData) {
    const setStatus = (cls, text) => {
      status.className = "form-status" + (cls ? " " + cls : "");
      status.textContent = text;
    };

    const sendToSalesforce = async (data) => {
      const endpoint = form.dataset.sfEndpoint;
      if (!endpoint) return null;
      // text/plain keeps this a CORS "simple request" (no preflight).
      const res = await fetch(endpoint, {
        method: "POST",
        headers: { "Content-Type": "text/plain;charset=UTF-8" },
        body: JSON.stringify(data),
      });
      const json = await res.json().catch(() => ({}));
      return { ok: res.ok && json.success, status: res.status, json };
    };

    const sendToFormcarry = async () => {
      const res = await fetch(form.action, {
        method: "POST",
        headers: { Accept: "application/json" },
        body: new FormData(form),
      });
      return res.ok;
    };

    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const btn = form.querySelector('button[type="submit"]');
      btn.disabled = true;
      setStatus("", "Sending…");

      const fd = new FormData(form);
      const data = Object.fromEntries(fd.entries());
      data.page = location.href.split("#")[0];

      try {
        let sf = null;
        try {
          sf = await sendToSalesforce(data);
        } catch (err) {
          sf = null; // network/CORS problem: use the email fallback
        }

        if (sf && sf.ok) {
          form.reset();
          const ref = sf.json.reference ? " Your reference is " + sf.json.reference + "." : "";
          setStatus("ok", "Thanks! I've received your message." + ref);
        } else if (sf && sf.status >= 400 && sf.status < 500 && sf.json.message) {
          setStatus("err", sf.json.message); // validation message from Salesforce
        } else if (await sendToFormcarry()) {
          form.reset();
          setStatus("ok", "Thanks! Your message has been sent.");
        } else {
          throw new Error("Both channels failed");
        }
      } catch (err) {
        setStatus("err", "Couldn't send right now. Please email me directly.");
      } finally {
        btn.disabled = false;
      }
    });
  }

  /* ---------- "Book a free call" buttons ----------
     Paste your Calendly (or Google Calendar booking) link here.
     While it's empty, the buttons open WhatsApp with a ready-made booking message. */
  const BOOKING_URL = "";
  if (BOOKING_URL) $$("a[data-book]").forEach((a) => (a.href = BOOKING_URL));

  /* ---------- Links that pre-select a service in the contact form ---------- */
  $$("a[data-service]").forEach((a) =>
    a.addEventListener("click", () => {
      const select = $("#cf-service");
      if (select) select.value = a.dataset.service;
    })
  );

  /* Links from other pages: index.html?service=Integration#contact */
  const wanted = new URLSearchParams(location.search).get("service");
  const serviceSelect = $("#cf-service");
  if (wanted && serviceSelect && [...serviceSelect.options].some((o) => o.value === wanted)) {
    serviceSelect.value = wanted;
  }

  /* ---------- Footer year ---------- */
  const year = $("#year");
  if (year) year.textContent = new Date().getFullYear();

  /* ---------- Project details page ---------- */
  const detailsRoot = $("#project-details");
  if (detailsRoot && window.PROJECTS) renderDetails(detailsRoot);

  /* ---------- Lightbox + scroll animations ---------- */
  if (window.GLightbox) GLightbox({ selector: ".glightbox" });
  window.addEventListener("load", () => {
    if (window.AOS) AOS.init({ duration: 800, easing: "ease-out-cubic", once: true, offset: 60 });
  });

  function renderDetails(root) {
    const params = new URLSearchParams(location.search);
    // ?v= kept for links shared before the redesign
    const id = params.get("id") || params.get("v");
    const order = window.PROJECT_ORDER || Object.keys(window.PROJECTS);
    const p = window.PROJECTS[id];

    if (!p) {
      root.innerHTML =
        '<div class="card glass" style="text-align:center">' +
        "<h1>Project not found</h1>" +
        '<p style="color:var(--muted);margin:12px 0 22px">That project link looks broken.</p>' +
        '<a class="btn btn-primary" href="index.html#projects">Back to projects</a></div>';
      return;
    }

    document.title = p.name + " · Faiz";
    const set = (sel, html) => {
      const el = $(sel, root);
      if (el) el.innerHTML = html;
    };

    set("[data-name]", p.name);
    set("[data-crumb]", p.name);
    set("[data-category]", p.category);
    set("[data-date]", p.date);
    set("[data-assoc]", p.association);
    set(
      "[data-tech]",
      p.tech
        .split(",")
        .map((t) => '<span class="chip sm">' + t.trim() + "</span>")
        .join("")
    );
    set("[data-prose]", p.paras.filter(Boolean).map((t) => "<p>" + t + "</p>").join(""));

    const link = $("[data-link]", root);
    if (p.link) {
      link.href = p.link;
      link.textContent = p.linkLabel || p.link.replace(/^https?:\/\//, "");
    } else {
      link.closest("li").remove();
    }
    const linkLabel = $("[data-link-label]", root);
    if (linkLabel) linkLabel.textContent = p.linkTitle || "Repository";

    const frame = $("[data-frame]", root);
    if (p.image) {
      frame.innerHTML =
        '<a class="glightbox" href="' + p.image + '"><img src="' + p.image + '" alt="' + p.name + ' screenshot" /></a>';
    } else {
      frame.classList.add("ph", p.ph || "ph-sky");
      frame.innerHTML = '<i class="bx ' + (p.icon || "bx-code-alt") + '"></i>';
    }

    const i = order.indexOf(id);
    const prev = order[(i - 1 + order.length) % order.length];
    const next = order[(i + 1) % order.length];
    const prevA = $("[data-prev]", root);
    const nextA = $("[data-next]", root);
    prevA.href = "portfolio-details.html?id=" + prev;
    prevA.innerHTML = '<i class="bx bx-left-arrow-alt"></i> ' + window.PROJECTS[prev].name;
    nextA.href = "portfolio-details.html?id=" + next;
    nextA.innerHTML = window.PROJECTS[next].name + ' <i class="bx bx-right-arrow-alt"></i>';
  }
})();
