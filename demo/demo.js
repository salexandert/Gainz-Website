const demo = document.querySelector(".demo-case");
const stages = [...demo.querySelectorAll("section")];
const stepLinks = [...demo.querySelectorAll(".step-strip a")];
const outcomeLinks = [...demo.querySelectorAll(".outcome-switch a")].filter(
  el => el && el.dataset && el.dataset.outcome
);
const OUTCOMES = ["confirmed", "unknown", "consistent"];
let activeOutcome = "unknown";

function showCase() {
  const choice = location.hash.slice(1);
  const step = [...OUTCOMES, "packet"].includes(choice) ? 2 : choice === "compare" ? 1 : 0;
  if (OUTCOMES.includes(choice)) {
    activeOutcome = choice;
  } else if (choice === "withdrawal") {
    activeOutcome = "unknown";
  }
  stepLinks[2].setAttribute("href", "#" + activeOutcome);

  stages.forEach((section, index) => {
    section.hidden = index !== step;
  });

  for (const result of OUTCOMES) {
    const el = document.getElementById(result);
    if (el) {
      el.hidden = step !== 2 || result !== activeOutcome;
    }
  }

  stepLinks.forEach((link, index) => {
    link.classList.toggle("is-active", index === step);
    link.classList.toggle("is-done", index < step);
    if (index === step) {
      link.setAttribute("aria-current", "step");
    } else {
      link.removeAttribute("aria-current");
    }
  });

  outcomeLinks.forEach(link => {
    const isCurrent = step === 2 && link.dataset.outcome === activeOutcome;
    link.classList.toggle("is-active", isCurrent);
    if (isCurrent) {
      link.setAttribute("aria-current", "page");
    } else {
      link.removeAttribute("aria-current");
    }
  });

  demo.style.setProperty("--progress", ((step + 1) * 100 / stages.length) + "%");

  if (location.hash && location.hash !== "#main") {
    const heading = stages[step].querySelector("h2");
    if (heading) {
      heading.focus({ preventScroll: true });
      heading.scrollIntoView({ block: "nearest" });
    }
  }
}

window.addEventListener("hashchange", showCase);
showCase();
