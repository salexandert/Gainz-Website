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
}

function testDemo() {
  const page = read("demo/index.html");
  assert.ok(page.includes("See what your records explain and what stays open."));
  const links = [...page.matchAll(/href="(#[^"]+)" data-step=/g)].map(([, href]) => ({
    href, classList: { toggle() {} }, setAttribute(key, value) { this[key] = value; }, removeAttribute() {}
  }));
  const stages = [0, 1, 2].map(() => ({ querySelector: () => null }));
  const outcomes = { unknown: {}, confirmed: {} };
  const demo = {
    querySelectorAll: selector => selector === "section" ? stages : links,
    style: { setProperty() {} }
  };
  let change;
  const location = { hash: "" };
  run("demo/demo.js", {
    location, window: { addEventListener: (_, handler) => { change = handler; } },
    document: { querySelector: () => demo, getElementById: id => outcomes[id] }
  });
  function visit(hash) { location.hash = hash; change(); }
  for (const hash of ["#unknown", "#confirmed", "#unknown"]) {
    visit(hash);
    visit(links[1].href);
    visit(links[2].href);
    assert.equal(stages[2].hidden, false);
    assert.equal(outcomes.unknown.hidden, hash !== "#unknown");
    assert.equal(outcomes.confirmed.hidden, hash !== "#confirmed");
  }
}

testGuides();
testDemo();
console.log("Guide searches and demo navigation passed.");
