// Run with node scripts/test-review.js. Exercise the static scripts without a browser.
const assert = require("assert").strict;
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const read = file => fs.readFileSync(path.join(__dirname, "..", file), "utf8");
const run = (file, context) => vm.runInNewContext(read(file), context, { filename: file });

function testGuides() {
  const articles = [...read("guides/index.html").matchAll(/<article id="([^"]+)" data-topics="([^"]+)" data-keywords="([^"]+)">([\s\S]*?)<\/article>/g)]
    .map(([, id, topics, keywords, body]) => ({
      id, dataset: { topics, keywords }, textContent: body.replace(/<[^>]+>/g, " ")
    }));
  let filter;
  const search = { value: "", addEventListener: (_, handler) => { filter = handler; } };
  run("guides/search.js", {
    document: {
      querySelectorAll: selector => selector === "#library article" ? articles : [],
      querySelector: selector => selector === "#guide-search" ? search : { addEventListener() {} }
    }
  });
  for (const phrase of ["Continue with unanswered questions", "Decision not saved",
    "Compare both records", "shareable review brief", "Ledger Live IN/OUT fees"]) {
    search.value = phrase;
    filter();
    const result = articles.find(a => !a.hidden && a.textContent.toLowerCase().includes(phrase.toLowerCase()));
    assert.ok(result, "Missing guide: " + phrase);
    assert.match(result.textContent, /Expected:/);
    assert.match(result.textContent, /If /);
  }
  for (const query of ["did I pay the right tax", "taxes paid", "match my return",
    "IRS transcript", "looks good", "when do I need a CPA"]) {
    search.value = query;
    filter();
    const hits = articles.filter(a => !a.hidden);
    assert.ok(hits.length >= 1, "Zero hits for guide query: " + query);
    for (const hit of hits) {
      if (["check-taxes-paid", "prior-filing-disagreement", "when-do-i-need-a-cpa", "irs-transcript-1099-da"].includes(hit.id)) {
        assert.match(hit.textContent, /Expected:/);
        assert.match(hit.textContent, /If /);
      }
    }
  }
  for (const id of ["check-taxes-paid", "prior-filing-disagreement", "when-do-i-need-a-cpa", "irs-transcript-1099-da"]) {
    const card = articles.find(a => a.id === id);
    assert.ok(card, "Missing required guide card: " + id);
    assert.match(card.textContent, /Expected:/);
    assert.match(card.textContent, /If /);
  }
}

function testDemo() {
  const page = read("demo/index.html");
  assert.ok(page.includes("See what your records explain and what stays open."));
  assert.ok(page.includes("Looks consistent so far &mdash; still have a CPA verify."));
  assert.ok(page.includes("$0.00"));
  assert.ok(page.includes('id="consistent"'));
  const links = [...page.matchAll(/href="(#[^"]+)" data-step=/g)].map(([, href]) => ({
    href, classList: { toggle() {} }, setAttribute(key, value) { this[key] = value; }, removeAttribute() {}
  }));
  const outcomeLinks = [...page.matchAll(/href="(#[^"]+)" data-outcome="([^"]+)"/g)].map(([, href, outcome]) => ({
    href, dataset: { outcome }, classList: { toggle() {} }, setAttribute(key, value) { this[key] = value; }, removeAttribute() {}
  }));
  assert.equal(outcomeLinks.length, 3, "Expected 3 outcome switch links in demo/index.html");
  const stages = [0, 1, 2].map(() => ({ querySelector: () => null }));
  const outcomes = { unknown: {}, confirmed: {}, consistent: {} };
  const demo = {
    querySelectorAll: selector => selector === "section" ? stages : selector === ".outcome-switch a" ? outcomeLinks : links,
    style: { setProperty() {} }
  };
  let change;
  const location = { hash: "" };
  run("demo/demo.js", {
    location, window: { addEventListener: (_, handler) => { change = handler; } },
    document: { querySelector: () => demo, getElementById: id => outcomes[id] }
  });
  function visit(hash) { location.hash = hash; change(); }
  for (const hash of ["#unknown", "#confirmed", "#consistent", "#unknown"]) {
    visit(hash);
    visit(links[1].href);
    visit(links[2].href);
    assert.equal(stages[2].hidden, false);
    assert.equal(outcomes.unknown.hidden, hash !== "#unknown");
    assert.equal(outcomes.confirmed.hidden, hash !== "#confirmed");
    assert.equal(outcomes.consistent.hidden, hash !== "#consistent");
  }
  visit("#withdrawal");
  assert.equal(stages[0].hidden, false);
  assert.equal(stages[1].hidden, true);
  assert.equal(stages[2].hidden, true);
  assert.equal(outcomes.consistent.hidden, true);
}

testGuides();
testDemo();
console.log("Guide searches and demo navigation passed.");
