import { execFile, spawn } from "child_process";
import { mkdir, rename, stat, writeFile } from "fs/promises";
import { promisify } from "util";
import { environment, LocalStorage, showToast, Toast } from "@raycast/api";
import path from "path";

const PID_KEY = "current-afplay-pid";
const SOURCE = path.join(environment.assetsPath, "player.swift");
const BINARY = path.join(environment.supportPath, "player");
const QUEUE_FILE = path.join(environment.supportPath, "queue.json");
const AUDIO_DIR = path.join(environment.supportPath, "audio");

export interface Track {
  id: string;
  title: string;
  composer: string;
  filename: string;
  downloadUrl: string;
  sourceUrl: string;
  license: string;
}

// Compile the Swift helper on first use, and again whenever its source changes.
async function ensurePlayer(): Promise<void> {
  const [source, binary] = await Promise.all([stat(SOURCE), stat(BINARY).catch(() => null)]);
  if (binary && binary.mtimeMs >= source.mtimeMs) return;
  try {
    await promisify(execFile)("/usr/bin/swiftc", ["-O", SOURCE, "-o", BINARY]);
  } catch (error) {
    throw new Error(`Couldn't build the player. Install Xcode Command Line Tools (xcode-select --install).\n${error}`);
  }
}

// Download a track into the cache unless it's already there. The player fetches later tracks itself.
async function download(track: Track): Promise<void> {
  const file = path.join(AUDIO_DIR, track.filename);
  if (await stat(file).catch(() => null)) return;
  await showToast({ style: Toast.Style.Animated, title: `Downloading ${track.title}…` });
  const response = await fetch(track.downloadUrl);
  if (!response.ok) throw new Error(`Couldn't download ${track.title} (HTTP ${response.status})`);
  // write to a temp name first so an interrupted download never looks like a cached track
  await writeFile(`${file}.part`, new Uint8Array(await response.arrayBuffer()));
  await rename(`${file}.part`, file);
}

export async function playQueue(tracks: Track[]): Promise<void> {
  await stopCurrent();
  await mkdir(AUDIO_DIR, { recursive: true });
  await ensurePlayer();
  await download(tracks[0]);

  const queue = tracks.map((track) => ({
    path: path.join(AUDIO_DIR, track.filename),
    url: track.downloadUrl,
    title: track.title,
    composer: track.composer,
  }));
  await writeFile(QUEUE_FILE, JSON.stringify(queue));

  // detached so the player becomes its own process group leader; killing -pid below stops it
  const child = spawn(BINARY, [QUEUE_FILE], { detached: true, stdio: "ignore" });
  child.unref();

  if (child.pid) {
    await LocalStorage.setItem(PID_KEY, child.pid);
  }
}

export async function stopCurrent(): Promise<void> {
  const pid = await LocalStorage.getItem<number>(PID_KEY);
  if (typeof pid === "number") {
    try {
      // the player may have finished on its own and macOS reused its PID: only kill it if it's still ours
      const { stdout } = await promisify(execFile)("/bin/ps", ["-p", String(pid), "-o", "comm="]);
      if (stdout.trim() === BINARY) process.kill(-pid);
    } catch {
      // already stopped (ps exits non-zero for a dead PID), nothing to do
    }
    await LocalStorage.removeItem(PID_KEY);
  }
}
