const demo = document.querySelector(".demo-case");
const stages = [...demo.querySelectorAll("section")];
function showCase() {
  const choice = location.hash.slice(1);
  const step = ["confirmed", "unknown"].includes(choice) ? 2 : choice === "compare" ? 1 : 0;
  stages.forEach((section, index) => { section.hidden = index !== step; });
  for (const result of ["confirmed", "unknown"]) {
    document.getElementById(result).hidden = result !== choice;
  }
  demo.style.setProperty("--progress", ((step + 1) * 100 / stages.length) + "%");
  if (location.hash && location.hash !== "#main") {
    const heading = stages[step].querySelector("h2");
    heading.focus({preventScroll: true});
    heading.scrollIntoView({block: "nearest"});
  }
}
window.addEventListener("hashchange", showCase);
showCase();
