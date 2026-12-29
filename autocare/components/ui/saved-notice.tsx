import { CircleCheck } from 'lucide-react';

/** "It worked", at the top of the page someone was taken to afterwards. */
export function SavedNotice({ children }: { children: React.ReactNode }) {
  return (
    <div
      role="status"
      className="flex items-start gap-4 rounded-2xl border-2 border-success/40 bg-success-tint p-5"
    >
      <CircleCheck className="mt-0.5 size-8 shrink-0 text-success" aria-hidden />
      <p className="text-lg font-bold text-success">{children}</p>
    </div>
  );
}
