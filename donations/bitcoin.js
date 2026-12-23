const copyBitcoin = document.getElementById("copy-bitcoin");
if (navigator.clipboard?.writeText) {
  copyBitcoin.hidden = false;
  copyBitcoin.addEventListener("click", async () => {
    const status = document.getElementById("bitcoin-status");
    try {
      await navigator.clipboard.writeText(document.getElementById("bitcoin-address").textContent.trim());
      status.textContent = "Bitcoin address copied.";
    } catch {
      status.textContent = "Select the Bitcoin address above to copy it manually.";
    }
  });
}
