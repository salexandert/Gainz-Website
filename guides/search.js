(() => {
  const search = document.querySelector('#guide-search');
  const topics = [...document.querySelectorAll('.guide-topics [aria-pressed]')];
  const normalize = text => text.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
  const guides = [...document.querySelectorAll('#library article')].map(element => ({
    element,
    text: normalize([element.textContent, element.dataset.topics, element.dataset.keywords].join(' '))
  }));
  let selected = '';
  // A pasted warning may contain arbitrary filenames, dates and asset quantities.
  const warnings = [
    ['missing-cost-basis', /\bunlinked sales?\b|\bmissing (?:acquisition |cost )?basis\b|\bneeds? earlier acquisition|\black(?:s)? complete acquisition support|\breward|\bstaking|\bairdrop|\bfork/],
    ['wrong-crypto-holdings', /\bholdings needed\b|\b(?:holdings|balance) mismatch\b|\bunknown date\b|\bunknown holdings?\b|\bledger\b/],
    ['cash-app-bitcoin-csv', /\b0 usd spot price\b|\bwhere did this withdrawal go\b|\bhundreds of questions\b|\bclean preview\b|\balready imported\b/],
    ['coinbase-gdax-missing-basis', /\bcoinbase sends?\b|\bledger(?:\s+live)?\b|\balready imported\b|\bclean preview\b|\bhundreds of questions\b|\bfolder\b|\breward/],
    ['start-here', /\bsave didn'?t work\b|\balready imported\b|\bfolder\b|\bclean preview\b/],
    ['crypto-audit-packet', /\bdraft output required\b|\bnot ready\b/],
    ['download', /\bsmartscreen\b|\berr blocked by client\b/],
    ['check-taxes-paid', /\bdid i pay the right tax\b|\btaxes paid\b|\bmatch my return\b/],
    ['prior-filing-disagreement', /\bdisagree\b|\blot queue\b|\bper wallet\b|\bwhole dollar\b/],
    ['when-do-i-need-a-cpa', /\bwhen do i need a cpa\b|\blooks good\b|\blooks consistent\b/],
    ['irs-transcript-1099-da', /\birs transcript\b|\brecord of account\b|\bwage and income\b|\bnoncovered\b/]
  ];
  function filter() {
    const query = normalize(search.value);
    const words = query.split(' ');
    let count = 0;
    for (const {element, text} of guides) {
      const warning = warnings.some(([id, pattern]) => id === element.id && pattern.test(query));
      const match = element.dataset.topics.includes(selected) && (warning || words.every(word => text.includes(word)));
      element.hidden = !match;
      if (match) count++;
    }
    for (const button of topics) button.setAttribute('aria-pressed', String(selected === button.textContent));
    document.querySelector('#guide-count').textContent = count + (count === 1 ? ' guide' : ' guides');
    document.querySelector('#guide-empty').hidden = count !== 0;
  }
  search.addEventListener('input', filter);
  for (const button of topics) button.addEventListener('click', () => {
    selected = selected === button.textContent ? '' : button.textContent;
    filter();
  });
  document.querySelector('#clear-guides').addEventListener('click', () => {
    selected = search.value = '';
    filter();
    search.focus();
  });
  filter();
  document.querySelector('#guide-tools').hidden = false;
})();
