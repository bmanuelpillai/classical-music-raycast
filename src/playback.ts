import { execFile, spawn } from "child_process";
import { mkdir, stat, writeFile } from "fs/promises";
import { promisify } from "util";
import { environment, LocalStorage } from "@raycast/api";
import path from "path";

// key name kept from the afplay days so an upgrade still stops an old player
const PID_KEY = "current-afplay-pid";
const SOURCE = path.join(environment.assetsPath, "player.swift");
const BINARY = path.join(environment.supportPath, "player");
const QUEUE_FILE = path.join(environment.supportPath, "queue.json");

export interface Track {
  id: string;
  title: string;
  composer: string;
  filename: string;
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

export async function playQueue(tracks: Track[]): Promise<void> {
  await stopCurrent();
  await mkdir(environment.supportPath, { recursive: true });
  await ensurePlayer();

  const queue = tracks.map((track) => ({
    path: path.join(environment.assetsPath, "audio", track.filename),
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
      process.kill(-pid);
    } catch {
      // already stopped, nothing to do
    }
    await LocalStorage.removeItem(PID_KEY);
  }
}
