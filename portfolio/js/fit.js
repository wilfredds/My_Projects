/* ==========================================================================
   Compare a job post with the work on this site.

   Paste a post. Every skill in it that this file knows by name is listed with
   the projects that use it, or marked as related, or as not here yet. It all
   happens in this page: the text is never stored and never sent anywhere.

   Each claim is checked against the projects themselves (package.json,
   pubspec.yaml, schema, tests), not against what would sound good. If a
   project changes, change its line here too.
   ========================================================================== */
(() => {
  'use strict';

  const form = document.getElementById('fit-form');
  if (!form) return;

  const still = window.matchMedia('(prefers-reduced-motion: reduce)');
  const mailLink = document.querySelector('.contact a[href^="mailto:"]');

  /* ------------------------------------------- what a skill can point to -- */
  const WORK = {
    fg: ['FloodGuard', 'projects/floodguard.html'],
    fl: ['Flare', 'projects/flare.html'],
    ac: ['AutoCare', 'projects/autocare.html'],
    hi: ['Hiroshi Master Grill', 'projects/hiroshi-master-grill.html'],
    rr: ['RallyReady', 'projects/rallyready.html'],
    bd: ['BadmintonPH', 'https://badminton-ph.web.app'],
    cm: ['CycleMind AI', 'projects/cyclemind-ai.html'],
    bg: ['Bike Guide PH', 'projects/bike-guide-ph.html'],
    cw: ['Corruption Watch PH', 'projects/corruption-watch-ph.html'],
    hr: ['Hiraya', 'https://hiraya-online.vercel.app'],
    site: ['this site', '#top'],
    certs: ['certificates', '#certificates'],
    code: ['GitHub', 'https://github.com/wilfredds/My_Projects']
  };

  /* ---------------------------------------------------------- the skills --
     [name, status, projects, patterns, note]

       shown  a project here uses it
       near   related: a certificate, or a close equivalent in use
       gap    not in any project here yet

     Patterns match whole words in any letter case. They run in this order and
     every match is blanked out of the text, so the specific ("React Native",
     "GitHub Actions") are found before the general ("React", "Git") can claim
     the same words.                                                         */
  const SKILLS = [
    ['React Native', 'near', 'cm', ['react[- ]native'], 'Mobile is Flutter here, not React Native.'],
    ['State management', 'shown', 'rr cm', ['state management', 'zustand', 'react[- ]query', 'tanstack(?: query)?', 'riverpod'], 'Zustand and React Query in RallyReady, Riverpod in CycleMind AI.'],
    ['Forms and validation', 'shown', 'ac hi', ['react[- ]hook[- ]form', 'zod', 'form validation'], 'React Hook Form in AutoCare. Zod checks what arrives in both.'],
    // Before Testing, which would otherwise take the "testing" in "penetration testing".
    ['Ethical hacking', 'near', 'certs', ['ethical hacking', 'penetration testing', 'pen ?testing', 'vulnerability assessments?', 'soc', 'mitre(?: att&ck)?'], 'Cisco Ethical Hacker certificate. Not done as a job yet.'],
    ['Networking', 'near', 'certs', ['computer networks?', 'networking', 'ccna', 'tcp/ip'], 'Cisco CCNA: Introduction to Networks, and Networking Basics.'],
    ['Vitest and Testing Library', 'shown', 'rr', ['vitest', '(?:react )?testing library'], 'Behind RallyReady’s 697 tests.'],
    ['Testing', 'shown', 'fg fl ac hi rr cw', ['unit tests?', 'unit testing', 'integration tests?', 'automated (?:tests?|testing)', 'test coverage', 'testing'], 'RallyReady alone has 697 tests.'],
    ['Tailwind CSS', 'shown', 'fg fl ac hi rr', ['tailwind(?:[- ]?css)?']],
    ['Next.js', 'shown', 'fl ac hi', ['next\\.?js', 'next js', 'app router']],
    // On its own only where a list of tools would name it, never "express interest".
    ['Express', 'shown', 'fg', ['express\\.?js', 'express server'], 'The server behind FloodGuard.', { exact: [
      '([,/(&+]\\s*|\\s(?:and|or|with|using|in)\\s+)(Express)(?![A-Za-z0-9]|\\s+(?:delivery|shipping|lane|entry))',
      '(^\\s*|\\n\\s*(?:[-*\u2022]\\s*)?)(Express)(?=\\s*(?:\\n|$|[,/)&+]))'
    ] }],
    ['Node.js', 'shown', 'fg ac hi cm', ['node\\.?js', 'node'], 'Express in FloodGuard, Next.js servers, and Cloud Functions in CycleMind AI.'],
    ['CI/CD', 'shown', 'fl ac hi rr', ['ci ?/ ?cd', 'continuous integration', 'continuous (?:delivery|deployment)', 'github actions', 'ci pipelines?'], 'GitHub Actions run the tests and the build on every push.'],
    ['Deployment', 'shown', 'fg fl ac hi rr', ['vercel', 'firebase hosting', 'github pages', 'deploy(?:ment|ments|ing|s)?', 'hosting'], 'Nine of the ten are deployed, on Vercel, Firebase Hosting and GitHub Pages.'],
    ['Git', 'shown', 'code', ['git', 'github', 'version control', 'pull requests?'], 'Six projects have public source code with their full history.'],
    ['PostgreSQL', 'shown', 'ac hi rr', ['postgres(?:ql)?', 'psql']],
    ['MySQL', 'shown', 'fg', ['mysql', 'mariadb'], 'The database behind FloodGuard.'],
    ['SQL', 'shown', 'fg ac hi rr', ['sql'], 'PostgreSQL in three projects, MySQL in one.'],
    ['Row-level security', 'shown', 'fl hi cw', ['row[- ]level security', 'rls', 'security rules'], 'Rules inside the database, with tests that try to break them.'],
    ['Application security', 'shown', 'hi site certs', ['web security', 'application security', 'app security', 'secure coding', 'cyber ?security', 'information security', 'owasp'], 'Tested access rules, a strict content security policy on this site, and a Cisco Ethical Hacker certificate.'],
    ['Role-based access', 'shown', 'fg fl ac hi', ['rbac', 'role[- ]based(?: access(?: control)?)?', 'user roles', 'access control']],
    ['Authentication', 'shown', 'fg fl ac hi cm', ['authentication', 'oauth ?2?(?:\\.0)?', 'next-?auth', 'auth', 'log ?ins?', 'sign[- ]?ins?'], 'Firebase in Flare, NextAuth in AutoCare, Supabase in Hiroshi, Google sign-in in CycleMind AI.'],
    ['Computer vision', 'shown', 'fg cm', ['computer vision', 'open ?cv', 'image processing', 'image recognition', 'vision models?'], 'OpenCV reads the river gauge in FloodGuard. A vision model inspects bikes in CycleMind AI.'],
    ['AI and LLM APIs', 'shown', 'cm', ['llms?', 'large language models?', 'generative ai', 'gen ?ai', 'ai integrations?', 'ai apis?', 'ai features', 'openai', 'chatgpt', 'claude', 'anthropic', 'gemini'], 'CycleMind AI calls Claude’s text and vision models through Cloud Functions.'],
    ['Serverless functions', 'shown', 'cm', ['serverless', 'cloud functions', 'firebase functions', 'edge functions'], 'They keep the AI key off the phone.'],
    ['REST APIs', 'shown', 'fg ac cm', ['rest(?:ful)?[- ]apis?', 'restful', 'web apis?', 'http apis?']],
    ['GraphQL', 'gap', '', ['graphql', 'apollo']],
    ['Redux', 'near', 'rr', ['redux(?: toolkit)?'], 'Zustand and React Query do that job in RallyReady.'],
    ['Jest', 'near', 'rr', ['jest'], 'Vitest, which runs Jest-style tests, not Jest itself.'],
    ['Webpack', 'near', 'rr fg', ['webpack'], 'Vite here, not Webpack.'],
    ['Vite', 'shown', 'fg rr', ['vite(?:js)?']],
    ['shadcn/ui and Radix', 'shown', 'ac rr', ['shadcn(?:/ui)?', 'radix(?: ui)?']],
    ['Framer Motion', 'shown', 'rr', ['framer[- ]motion']],
    ['React', 'shown', 'fg fl ac hi rr bd', ['react(?:\\.?js)?(?!\\s+to(?![a-z]))']],
    ['TypeScript', 'shown', 'fl ac hi rr', ['typescript']],
    // "js" must not be the tail of Next.js or Node.js, which are caught above.
    ['JavaScript', 'shown', 'bg cw site', ['javascript', 'ecmascript', 'es6', 'js'], 'Two projects with no framework, and this site.', { before: '[^a-z0-9.]' }],
    ['Sass/SCSS', 'gap', '', ['sass', 'scss']],
    ['HTML and CSS', 'shown', 'bg cw site', ['html5?', 'css3?']],
    ['Bootstrap', 'shown', 'cw', ['bootstrap']],
    ['Responsive design', 'shown', 'hi bg site', ['responsive(?: web)? design', 'responsive (?:web ?sites?|layouts?|uis?|interfaces?|pages?|web)', 'mobile[- ]first', 'mobile[- ]responsive']],
    ['Accessibility', 'shown', 'site', ['accessibility', 'a11y', 'wcag', 'aria', 'screen readers?'], 'Contrast measured to WCAG AA in both themes, and everything works from the keyboard.'],
    ['Installable web apps', 'shown', 'ac rr bg', ['pwas?', 'progressive web apps?', 'service workers?', 'offline[- ]first']],
    ['Flutter', 'shown', 'cm', ['flutter']],
    ['Dart', 'shown', 'cm', ['dart']],
    ['Mobile apps', 'shown', 'cm', ['mobile (?:app|application)s?(?: development| developer)?', 'cross[- ]platform'], 'Flutter, published for the web.'],
    ['Firebase', 'shown', 'fl bd cm bg cw', ['firebase', 'firestore', 'cloud firestore']],
    ['Google Cloud', 'near', 'cm', ['google cloud(?: platform)?', 'gcp'], 'Firebase, which runs on Google Cloud. No other GCP services.'],
    ['Supabase', 'shown', 'hi rr', ['supabase']],
    ['Prisma', 'shown', 'ac', ['prisma', 'orms?']],
    ['MongoDB', 'gap', '', ['mongo(?:db)?']],
    ['Docker', 'near', 'ac', ['docker(?:[- ]compose)?', 'containers?', 'containeri[sz]ation'], 'Docker Compose for AutoCare’s local database, not production containers.'],
    ['Kubernetes', 'gap', '', ['kubernetes', 'k8s']],
    ['AWS', 'near', 'certs', ['aws', 'amazon web services', 'ec2', 's3'], 'An AWS Educate compute badge. No AWS in production yet.'],
    ['Cloud computing', 'near', 'certs', ['cloud computing', 'cloud systems?', 'cloud infrastructure', 'cloud platforms?', 'cloud services', 'cloud fundamentals'], 'Certified Cloud System Analyst, October 2026. Projects run on Vercel and Firebase, not on servers of their own.'],
    ['Azure', 'gap', '', ['azure']],
    ['SAP Business One', 'near', 'certs', ['sap(?: business one)?', 'erp'], 'Student courseware certificate, not used in a project.'],
    ['Django', 'gap', '', ['django']],
    ['Flask', 'gap', '', ['flask']],
    ['Python', 'shown', 'fg certs', ['python'], 'The gauge reader in FloodGuard, and Cisco Python Essentials 2.'],
    ['Charts and dashboards', 'shown', 'fg ac rr', ['data visuali[sz]ations?', 'dashboards?', 'charts?', 'recharts']],
    ['Data analysis', 'near', 'certs', ['data analy(?:sis|tics|st)', 'pandas', 'exploratory data analysis'], 'DataCamp Associate Data Analyst certificate.'],
    ['More than one language', 'shown', 'ac rr bg', ['i18n', 'internationali[sz]ation', 'locali[sz]ation', 'l10n', 'multilingual', 'multi-language'], 'AutoCare ships in six languages, Filipino among them.'],
    ['Clean Architecture', 'shown', 'cm', ['clean architecture']],
    ['Maps', 'shown', 'fg cm site', ['google maps(?: api)?', 'maps api', 'leaflet', 'openstreetmap'], 'Leaflet in FloodGuard, Google Maps in CycleMind AI, and the map you scrolled past.'],
    ['IoT and embedded', 'near', 'fg', ['iot', 'internet of things', 'embedded(?: systems?)?', 'microcontrollers?', 'esp8266', 'nodemcu', 'gsm', 'sensors?'], 'FloodGuard began as a NodeMCU board and a GSM module on a bench. It now reads a camera instead.'],
    ['Leadership', 'shown', 'fg', ['leadership', 'team lead(?:er)?', 'lead(?:ing)? a team', 'led a team'], 'Team leader of the FloodGuard capstone.'],
    // Capital-U Unity only, and not "Unity of purpose": the engine, not the word.
    ['Unity and C#', 'shown', 'hr', ['c#', 'csharp', 'c sharp', 'unity3d', 'unity engine'], 'Hiraya, which plays in the browser.', { exact: ['(^|[^A-Za-z0-9])(Unity(?!\\s+of(?![a-z])))(?![A-Za-z0-9])'] }],
    ['.NET', 'gap', '', ['\\.net', 'asp\\.net(?: core)?', 'dotnet'], '', { before: '[^a-z0-9]' }],
    ['Angular', 'gap', '', ['angular(?:js)?']],
    ['Vue', 'gap', '', ['vue(?:\\.?js)?', 'nuxt(?:\\.?js)?']],
    ['Svelte', 'gap', '', ['svelte(?:kit)?']],
    ['jQuery', 'gap', '', ['jquery']],
    ['Java', 'gap', '', ['java', 'spring boot', 'spring framework']],
    ['Kotlin', 'gap', '', ['kotlin']],
    ['PHP', 'gap', '', ['php']],
    ['Laravel', 'gap', '', ['laravel']],
    ['Go', 'gap', '', ['golang']],
    ['Ruby on Rails', 'gap', '', ['ruby on rails', 'ruby']],
    ['Storybook', 'gap', '', ['storybook']],
    ['Cypress', 'gap', '', ['cypress']],
    ['Selenium', 'gap', '', ['selenium']],
    ['Figma', 'shown', 'fl', ['figma'], 'Flare was first built from the client’s Figma file.'],
    ['WordPress', 'gap', '', ['wordpress']]
  ].map(([name, status, work, find, note = '', { before = '[^a-z0-9]', exact = [] } = {}]) => ({
    name,
    status,
    note,
    work: work ? work.split(' ') : [],
    // Written without lookbehind, so it runs in every browser this site supports.
    patterns: [
      ...find.map((f) => new RegExp(`(^|${before})(${f})(?![a-z0-9])`, 'gi')),
      ...exact.map((f) => new RegExp(f, 'g'))
    ]
  }));

  const SAMPLE = [
    'Sample post: Junior Front-End Developer',
    '',
    'We are looking for a junior front-end developer to build and maintain our customer-facing web apps.',
    '',
    'What you will do',
    '- Build responsive UIs in React and TypeScript, styled with Tailwind CSS',
    '- Turn Figma files into pages and connect them to REST APIs',
    '- Write unit tests and review pull requests in Git',
    '',
    'Nice to have',
    '- Experience with Next.js or Vue',
    '- Familiarity with Docker'
  ].join('\n');

  const RANK = { shown: 0, near: 1, gap: 2 };

  const compare = (text) => {
    let left = ` ${text.replace(/[\u2018\u2019]/g, "'").replace(/[\u2013\u2014]/g, '-')} `;
    const found = [];
    SKILLS.forEach((skill) => {
      let first = -1;
      skill.patterns.forEach((pattern) => {
        left = left.replace(pattern, (all, lead, word, at) => {
          const start = at + lead.length;
          if (first === -1 || start < first) first = start;
          return lead + word.replace(/[^\n]/g, ' ');
        });
      });
      if (first !== -1) found.push({ skill, first });
    });
    return found.sort((a, b) => RANK[a.skill.status] - RANK[b.skill.status] || a.first - b.first).map((f) => f.skill);
  };

  /* ------------------------------------------------------------ the page -- */
  const input = document.getElementById('fit-input');
  const idle = document.getElementById('fit-idle');
  const result = document.getElementById('fit-result');
  const status = document.getElementById('fit-status');

  const el = (tag, cls, ...children) => {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    node.append(...children);
    return node;
  };
  const MARKS = {
    shown: 'M4 12.5l5 5 11-12',
    near: 'M4 12c2.6-4 5.4-4 8 0s5.4 4 8 0',
    gap: 'M12 5a7 7 0 1 1 0 14 7 7 0 1 1 0-14'
  };
  const SPOKEN = { shown: 'Shown here: ', near: 'Related: ', gap: 'Not here yet: ' };
  const mark = (kind) => {
    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('aria-hidden', 'true');
    const path = document.createElementNS(ns, 'path');
    path.setAttribute('d', MARKS[kind]);
    svg.append(path);
    return svg;
  };
  const linkTo = (key) => {
    const [name, href] = WORK[key];
    const a = el('a', '', name);
    a.href = href;
    if (href.startsWith('http')) { a.target = '_blank'; a.rel = 'noopener'; }
    return a;
  };

  const asText = (skills) => {
    const of = (kind) => skills.filter((s) => s.status === kind);
    const lines = ['Francis Wilfred Antiporda, compared with a job post'];
    if (of('shown').length) lines.push('', `Shown in projects (${of('shown').length})`, ...of('shown').map((s) => `- ${s.name}: ${s.work.map((w) => WORK[w][0]).join(', ')}`));
    if (of('near').length) lines.push('', `Related (${of('near').length})`, ...of('near').map((s) => `- ${s.name}: ${s.note}`));
    if (of('gap').length) lines.push('', `Not on the site yet (${of('gap').length})`, `- ${of('gap').map((s) => s.name).join(', ')}`);
    lines.push('', `${location.origin}/`);
    return lines.join('\n');
  };

  const reset = () => {
    result.hidden = true;
    result.replaceChildren();
    idle.hidden = false;
    input.value = '';
    status.textContent = 'Showing every skill.';
    input.focus();
  };
  const resetButton = () => {
    const b = el('button', 'btn', 'Back to every skill');
    b.type = 'button';
    b.addEventListener('click', reset);
    return b;
  };

  const run = () => {
    const text = input.value.trim();
    if (!text) {
      status.textContent = 'Paste a job post first, or try the sample.';
      input.focus();
      return;
    }
    const skills = compare(text);
    const shown = skills.filter((s) => s.status === 'shown').length;
    const near = skills.filter((s) => s.status === 'near').length;
    const gap = skills.length - shown - near;
    idle.hidden = true;
    result.hidden = false;

    if (!skills.length) {
      result.replaceChildren(
        el('p', 'fit-none-title', 'No skills I check for are named in this text.'),
        el('p', '', 'It looks for technical skills by name, like React, SQL or Flutter. Try the requirements part of the post.'),
        el('div', 'fit-next', resetButton())
      );
      status.textContent = 'No skills found in this text.';
      return;
    }

    const bar = el('ol', 'fit-bar', ...skills.map((s) => el('li', `is-${s.status}`)));
    bar.setAttribute('aria-hidden', 'true');
    const legend = [shown && `${shown} shown in projects`, near && `${near} related`, gap && `${gap} not here yet`].filter(Boolean);
    const summary = el('div', 'fit-summary',
      el('p', 'fit-count', el('span', 'fit-num', String(shown)), ` of the ${skills.length} skills in this post ${shown === 1 ? 'is' : 'are'} in my projects`),
      bar,
      el('p', 'fit-legend', legend.join(', ')));

    const rows = el('ul', 'fit-rows', ...skills.map((s) => {
      const proof = el('span', 'fit-proof');
      if (s.status === 'gap') proof.append(el('span', 'fit-quiet', 'Not in a project here yet'));
      s.work.forEach((w, n) => proof.append(...(n ? [', '] : []), linkTo(w)));
      if (s.note) proof.append(el('span', 'fit-note', s.note));
      return el('li', `fit-row is-${s.status}`,
        el('span', 'fit-mark', mark(s.status)),
        el('span', 'fit-skill', el('span', 'sr-only', SPOKEN[s.status]), s.name),
        proof);
    }));

    const next = el('div', 'fit-next');
    if (mailLink) {
      const mail = el('a', 'btn btn-main', 'Email me about this role');
      mail.href = `${mailLink.getAttribute('href')}?subject=${encodeURIComponent('About a role we are hiring for')}` +
        `&body=${encodeURIComponent(`Hi Francis,\n\nI compared our job post with your portfolio: ${shown} of ${skills.length} skills are in your projects.\n\n`)}`;
      next.append(mail);
    }
    if (navigator.clipboard) {
      const copy = el('button', 'btn', 'Copy the comparison');
      copy.type = 'button';
      copy.addEventListener('click', () => {
        navigator.clipboard.writeText(asText(skills)).then(() => 'Copied', () => 'Copying was blocked').then((said) => {
          copy.textContent = said;
          status.textContent = said;
          setTimeout(() => { copy.textContent = 'Copy the comparison'; }, 1800);
        });
      });
      next.append(copy);
    }
    next.append(resetButton());

    [...bar.children, ...rows.children].forEach((node, i) => node.style.setProperty('--i', i % skills.length));
    result.replaceChildren(summary, rows, next,
      el('p', 'fit-scope', `It knows ${SKILLS.length} technical skills by name. Years of experience, degrees and people skills are for a conversation.`));
    result.classList.remove('is-new');
    void result.offsetWidth;
    result.classList.add('is-new');
    status.textContent = `${shown} of ${skills.length} skills in this post are in projects here.${near ? ` ${near} related.` : ''}${gap ? ` ${gap} not here yet.` : ''}`;

    // On a phone the answer lands below the form, so bring it into view.
    if (result.getBoundingClientRect().top > window.innerHeight * 0.6 || result.getBoundingClientRect().top < 0) {
      result.scrollIntoView({ behavior: still.matches ? 'auto' : 'smooth', block: 'start' });
    }
  };

  form.addEventListener('submit', (e) => { e.preventDefault(); run(); });
  // Pasting is the whole point, so a paste compares by itself.
  input.addEventListener('paste', () => setTimeout(run, 0));
  input.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); run(); }
  });
  document.getElementById('fit-sample').addEventListener('click', () => { input.value = SAMPLE; run(); });
})();
