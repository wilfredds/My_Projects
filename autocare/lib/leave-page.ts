/**
 * Go to another page the old-fashioned way: a full page load.
 *
 * Used when what the person may open has just changed — they logged in, chose
 * their own password. Next.js keeps the answers to pages it has already looked
 * up, including "you may not go there, change your password first", and a
 * normal in-app link would act on that old answer. That is what left new staff
 * on the "change your password" page after they had changed it.
 *
 * The promise stays open until the page is left, so a button that waits for it
 * keeps saying "Sandali lang…" on a slow connection instead of looking
 * finished. (If the browser brings this page back later, it resolves.)
 */
export function leaveFor(path: string): Promise<void> {
  window.location.assign(path);
  return new Promise((resolve) => {
    window.addEventListener('pageshow', () => resolve(), { once: true });
  });
}
