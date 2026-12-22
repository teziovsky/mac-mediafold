import type { FolderId } from "./i18n/copy";

export type Scene = "peaks" | "sea" | "forest" | "dunes" | "city" | "snow";

export interface Item {
  id: string;
  scene: Scene;
  /** The year the file claims, shown on the picture. */
  year: string;
  /** Where it belongs. */
  folder: FolderId;
  /** Minutes and seconds; only the film has it. */
  duration?: string;
}

/** The album, in the order it shows: mixed on purpose. The fifth item's file says 2025, but it was taken in 2019. */
export const items: Item[] = [
  { id: "a", scene: "sea", year: "2024", folder: "2024" },
  { id: "b", scene: "peaks", year: "2019", folder: "2019" },
  { id: "c", scene: "city", year: "2023", folder: "2023" },
  { id: "d", scene: "dunes", year: "2024", folder: "2024" },
  { id: "e", scene: "snow", year: "2025", folder: "2019" },
  { id: "f", scene: "forest", year: "2023", folder: "2023/Videos", duration: "0:42" },
  { id: "g", scene: "forest", year: "2019", folder: "2019" },
  { id: "h", scene: "peaks", year: "2024", folder: "2024" },
  { id: "i", scene: "sea", year: "2023", folder: "2023" },
  { id: "j", scene: "city", year: "2024", folder: "2024" },
  { id: "k", scene: "dunes", year: "2019", folder: "2019" },
  { id: "l", scene: "snow", year: "2023", folder: "2023" },
];

export const isWrong = (item: Item) => !item.folder.startsWith(item.year);
