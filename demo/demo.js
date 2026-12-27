const demo = document.querySelector(".demo-case");
const stages = [...demo.querySelectorAll("section")];
const stepLinks = [...demo.querySelectorAll(".step-strip a")];
let activeOutcome = "unknown";

function showCase() {
  const choice = location.hash.slice(1);
  const step = ["confirmed", "unknown", "packet"].includes(choice) ? 2 : choice === "compare" ? 1 : 0;
  if (choice === "unknown" || choice === "confirmed") {
    activeOutcome = choice;
  } else if (choice === "withdrawal") {
    activeOutcome = "unknown";
  }
  stepLinks[2].setAttribute("href", "#" + activeOutcome);

  stages.forEach((section, index) => {
    section.hidden = index !== step;
  });

  for (const result of ["confirmed", "unknown"]) {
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
