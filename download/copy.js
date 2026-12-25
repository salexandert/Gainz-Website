(() => {
  const buttons = document.querySelectorAll(".copy-command");
  if (!navigator.clipboard?.writeText) {
    return;
  }

  for (const button of buttons) {
    button.hidden = false;
    button.addEventListener("click", async () => {
      const container = button.closest(".command-copy-row");
      const code = container?.querySelector("code");
      const status = container?.querySelector(".copy-status");
      if (!code) {
        return;
      }
      const command = code.textContent.trim();
      const defaultLabel = button.dataset.defaultLabel || button.textContent;
      button.dataset.defaultLabel = defaultLabel;
      try {
        await navigator.clipboard.writeText(command);
        button.textContent = "Copied";
        if (status) {
          status.textContent = "Command copied to clipboard.";
        }
        window.clearTimeout(button._copyTimer);
        button._copyTimer = window.setTimeout(() => {
          button.textContent = defaultLabel;
          if (status) {
            status.textContent = "";
          }
        }, 2000);
      } catch {
        if (status) {
          status.textContent = "Select the command above to copy it manually.";
        }
      }
    });
  }
})();
