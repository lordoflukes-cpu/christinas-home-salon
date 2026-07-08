#!/usr/bin/env bash
# extract-leo.sh — build a standalone Leo app from christinas-home-salon@main.
#
# READ-ONLY against this repo: uses `git archive` to pull files out of the
# `main` ref's history in a single pass (handles files and directories
# correctly). Never checks out, modifies, or pushes to main, the checkpoint
# branch, or any other ref here. Does not touch Leo's Supabase data.
#
# Usage: bash extract-leo.sh /path/to/new/leo-checkout
# Prereq: an empty (or freshly-cloned) target repo already exists there.

set -euo pipefail

TARGET="${1:?Usage: bash extract-leo.sh /path/to/new/leo-checkout}"
SRC_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REF="origin/main"   # verified: Leo's canonical, current home

if [ ! -d "$TARGET/.git" ]; then
  echo "ERROR: $TARGET is not a git repo. Clone the empty 'leo' repo there first." >&2
  exit 1
fi

cd "$SRC_REPO_DIR"
git rev-parse --verify "$REF" >/dev/null 2>&1 || { echo "ERROR: $REF not fetched. Run: git fetch origin main" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PATHS=(
  "src/app/leo"
  "src/app/api/leo"
  "src/lib/leo"
  "src/components/leo"
  "public/leo"
  "supabase/migrations/0001_leo_push.sql"
  "supabase/migrations/0002_leo_push_cron.example.sql"
  "supabase/migrations/0003_leo_rows.sql"
  "supabase/functions/leo-push"
  "docs/leo-cloud-sync.md"
  "scripts/gen-leo-icons.mjs"
  "src/components/ui/button.tsx"
  "src/components/ui/card.tsx"
  "src/components/ui/input.tsx"
  "src/components/ui/sheet.tsx"
  "src/components/ui/label.tsx"
  "src/components/ui/use-toast.ts"
  "src/components/ui/toast.tsx"
  "src/components/ui/textarea.tsx"
  "src/components/ui/dialog.tsx"
  "src/components/ui/badge.tsx"
  "src/components/ui/checkbox.tsx"
  "src/components/ui/skeleton.tsx"
  "src/lib/utils.ts"
  "src/lib/time/clock.ts"
  "src/lib/rate-limit.ts"
)

echo "== Verifying every path exists on ${REF} =="
for p in "${PATHS[@]}"; do
  git cat-file -e "${REF}:${p}" 2>/dev/null || { echo "ERROR: missing on ${REF}: ${p}" >&2; exit 1; }
done

echo "== Archiving Leo's files out of ${REF} (single git archive pass — handles files+dirs correctly) =="
git archive "${REF}" -- "${PATHS[@]}" | tar -x -C "$WORK"

echo "== Adding Leo's test files =="
mkdir -p "$WORK/tests/unit"
git ls-tree -r --name-only "$REF" | grep '^tests/unit/leo-' | while read -r t; do
  git show "${REF}:${t}" > "$WORK/$t"
done

echo "== Copying into target: $TARGET (exact structure preserved) =="
cp -R "$WORK/." "$TARGET/"

echo "== Writing root-level config (package.json, tsconfig, tailwind, etc.) =="
cat > "$TARGET/package.json" <<'PKGJSON'
{
  "name": "leo",
  "private": true,
  "version": "1.0.0",
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start",
    "lint": "next lint",
    "test": "vitest",
    "test:ci": "vitest --run --coverage"
  },
  "dependencies": {
    "next": "^14.2.0",
    "react": "^18.3.0",
    "react-dom": "^18.3.0",
    "@anthropic-ai/sdk": "^0.106.0",
    "@supabase/supabase-js": "^2.108.2",
    "idb": "^8.0.3",
    "@radix-ui/react-checkbox": "^1.1.0",
    "@radix-ui/react-dialog": "^1.1.0",
    "@radix-ui/react-label": "^2.1.0",
    "@radix-ui/react-slot": "^1.1.0",
    "@radix-ui/react-toast": "^1.2.0",
    "class-variance-authority": "^0.7.0",
    "clsx": "^2.1.0",
    "tailwind-merge": "^2.3.0",
    "lucide-react": "^0.400.0",
    "framer-motion": "^11.0.0",
    "react-hook-form": "^7.51.0",
    "zod": "^3.23.0",
    "zustand": "^4.5.0"
  },
  "devDependencies": {
    "typescript": "^5.4.0",
    "@types/node": "^20.12.0",
    "@types/react": "^18.3.0",
    "@types/react-dom": "^18.3.0",
    "tailwindcss": "^3.4.0",
    "tailwindcss-animate": "^1.0.7",
    "autoprefixer": "^10.4.0",
    "postcss": "^8.4.0",
    "eslint": "^8.57.0",
    "eslint-config-next": "^14.2.0",
    "vitest": "^1.6.0",
    "@vitejs/plugin-react": "^4.3.0",
    "jsdom": "^24.0.0",
    "fake-indexeddb": "^6.2.5",
    "@testing-library/react": "^15.0.0",
    "@testing-library/jest-dom": "^6.4.0"
  }
}
PKGJSON

cat > "$TARGET/tsconfig.json" <<'TSCONFIG'
{
  "compilerOptions": {
    "target": "ES2017",
    "lib": ["dom", "dom.iterable", "esnext"],
    "allowJs": true,
    "skipLibCheck": true,
    "strict": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "esnext",
    "moduleResolution": "bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "preserve",
    "incremental": true,
    "plugins": [{ "name": "next" }],
    "paths": { "@/*": ["./src/*"] }
  },
  "include": ["next-env.d.ts", "**/*.ts", "**/*.tsx", ".next/types/**/*.ts"],
  "exclude": ["node_modules"]
}
TSCONFIG

cat > "$TARGET/next.config.js" <<'NEXTCONFIG'
/** @type {import('next').NextConfig} */
const nextConfig = {};
module.exports = nextConfig;
NEXTCONFIG

cat > "$TARGET/tailwind.config.ts" <<'TAILWINDCONFIG'
import type { Config } from 'tailwindcss';

const config: Config = {
  darkMode: ['class'],
  content: ['./src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        border: 'hsl(var(--border))',
        background: 'hsl(var(--background))',
        foreground: 'hsl(var(--foreground))',
      },
    },
  },
  plugins: [require('tailwindcss-animate')],
};
export default config;
TAILWINDCONFIG

cat > "$TARGET/postcss.config.js" <<'POSTCSSCONFIG'
module.exports = { plugins: { tailwindcss: {}, autoprefixer: {} } };
POSTCSSCONFIG

mkdir -p "$TARGET/src/styles"
cat > "$TARGET/src/styles/globals.css" <<'GLOBALSCSS'
@tailwind base;
@tailwind components;
@tailwind utilities;
GLOBALSCSS

cat > "$TARGET/src/app/layout.tsx" <<'ROOTLAYOUT'
import type { Metadata, Viewport } from 'next';
import '@/styles/globals.css';

export const metadata: Metadata = {
  title: { absolute: 'Leo' },
  description: "Leo's baby tracker",
};

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
ROOTLAYOUT

cat > "$TARGET/src/app/page.tsx" <<'ROOTPAGE'
import { redirect } from 'next/navigation';
export default function Home() {
  redirect('/leo');
}
ROOTPAGE

cat > "$TARGET/.env.example" <<'ENVEXAMPLE'
# --- Leo cloud sync (required for shared sync between phones) -------------
# Find in Supabase: Settings (gear) -> API. Same project Leo already used.
NEXT_PUBLIC_SUPABASE_URL=
NEXT_PUBLIC_SUPABASE_ANON_KEY=

# --- Ask Leo AI helper (optional) ------------------------------------------
# Server-only. No NEXT_PUBLIC_ prefix, never expose in the client.
ANTHROPIC_API_KEY=

# --- Leo voice (optional) — ElevenLabs -------------------------------------
ELEVENLABS_API_KEY=
ELEVENLABS_VOICE_ID=
ELEVENLABS_MODEL=eleven_multilingual_v2

# --- Push notifications (optional) -----------------------------------------
# Public half only (safe to ship). Private key + VAPID_SUBJECT are Supabase
# Edge Function secrets — NEVER put them here. See docs/leo-cloud-sync.md.
NEXT_PUBLIC_VAPID_PUBLIC_KEY=
ENVEXAMPLE

cat > "$TARGET/.gitignore" <<'GITIGNORE'
node_modules/
.next/
.env.local
.env*.local
coverage/
GITIGNORE

cat > "$TARGET/vitest.config.ts" <<'VITESTCONFIG'
import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';
import path from 'path';

export default defineConfig({
  plugins: [react()],
  test: {
    environment: 'jsdom',
    setupFiles: [],
  },
  resolve: {
    alias: { '@': path.resolve(__dirname, './src') },
  },
});
VITESTCONFIG

echo ""
echo "== Sanity check: did Leo's real files land? =="
if [ -f "$TARGET/src/lib/leo/age.ts" ] && [ -f "$TARGET/src/app/leo/page.tsx" ]; then
  echo "OK — src/lib/leo/age.ts and src/app/leo/page.tsx are real files."
else
  echo "WARNING: expected files missing — extraction may have failed again." >&2
fi

echo ""
echo "== Done. Next steps: =="
echo "  cd $TARGET"
echo "  cp .env.example .env.local   # fill in the real values (same Supabase project)"
echo "  npm install"
echo "  npm run build"
echo "  npx vitest run          # expect the ~36 Leo tests green"
echo "  git add -A && git commit -m 'Import Leo from christinas-home-salon@main' && git push"
