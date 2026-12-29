import type { Copy } from "./copy";

export const pl: Copy = {
  lang: "pl",
  path: "/pl/",
  title: "Mediafold: każde zdjęcie w swoim roku",
  description:
    "Darmowa aplikacja na Maca, która kopiuje zdjęcia i filmy z iCloud, naprawia daty, układa pliki w folderach lat i przenosi je na dysk. Wypróbuj na tej stronie.",
  nav: {
    label: "Główna",
    workflows: "Tryby",
    safety: "Bezpieczeństwo",
    privacy: "Prywatność",
    before: "Zanim zainstalujesz",
    install: "Instalacja",
  },
  other: { label: "English", path: "/", lang: "en" },
  hero: {
    title: "Każde zdjęcie w swoim roku.",
    lead: "Mediafold kopiuje zdjęcia i filmy z iCloud, naprawia ich daty i układa je w zwykłych folderach, które otworzysz bez żadnej aplikacji.",
    download: "Pobierz na Maca",
    source: "Kod na GitHubie",
    fine: "Za darmo, na licencji MIT. Wymaga macOS 26 lub nowszego.",
  },
  notYet: "Jeszcze niedostępne",
  demo: {
    label: "Wypróbuj: pomieszany album zmienia się w uporządkowane archiwum",
    home: "Start",
    albums: "Albumy",
    albumNames: ["Rodzina", "Góry", "Urodziny", "Pies", "Zrzuty ekranu"],
    summary: "11 zdjęć, 1 film",
    organize: "Porządkuj",
    startOver: "Od nowa",
    library: "Zdjęcia w albumie",
    photo: "Zdjęcie, rok w pliku:",
    video: "Film, rok w pliku:",
    wrongYear: "Jeden plik ma zły rok: 2025.",
    emptied: "Nie ma już nic do uporządkowania",
    emptiedDetail: "Wszystkie 12 plików jest w archiwum.",
    archive: "Archiwum",
    empty: "Pusty",
    counts: { "2019": "4 pliki", "2023": "3 pliki", "2023/Videos": "1 plik", "2024": "4 pliki" },
    corrected: "W jednym pliku był rok 2025. Starsza data w nim to 2019.",
    organized: "Uporządkowano. 2019: 4 pliki. 2023: 3 pliki. 2023/Videos: 1 plik. 2024: 4 pliki.",
    startedOver: "Wszystkie 12 plików wróciło do albumu.",
    inTheApp: "W aplikacji to osobne kroki: eksport, naprawa dat, porządkowanie. Naprawę dat i przenoszenie najpierw potwierdzasz.",
  },
  workflowsTitle: "Z iCloud do folderów, z folderów na dysk.",
  workflowsLead: "Trzy tryby. Użyj ich po kolei albo tylko tego, którego potrzebujesz.",
  workflows: {
    export: {
      name: "Eksport ze Zdjęć iCloud",
      title: "Skopiuj album z iCloud",
      text: "Wybierz album, przejrzyj go i skopiuj do folderu na Macu, od razu z podziałem na lata, jeśli chcesz. Nic nie jest ponownie kompresowane.",
      detail:
        "Razem ze zdjęciami filmy Live Photo i oryginały RAW. Edytowane zdjęcie eksportuje się po edycji, chyba że wybierzesz oryginał. Wszystko zostaje w bibliotece.",
      path: ["Eksport", "2023", "IMG_2841.HEIC"],
    },
    local: {
      name: "Porządkowanie plików",
      title: "Zrób porządek w folderze",
      text: "Wskaż dowolny folder. Mediafold znajdzie błędne daty, stare formaty filmów i pliki w złym roku, a potem pokaże, co by zmienił.",
      detail: "Daty ustawia na najstarszą poprawną, jaką znajdzie. Zdjęcia trafiają do folderu roku, a filmy do folderu w jego środku.",
      path: ["Archiwum", "2023", "Videos", "IMG_2907.MOV"],
    },
    drive: {
      name: "Przenoszenie na dysk zewnętrzny",
      title: "Przenieś na dysk",
      text: "Przenosi gotowe lata na dysk zewnętrzny i zachowuje te same foldery. Pliki, które wymagają jeszcze pracy, zostają na miejscu, z podanym powodem.",
      detail: "Każda kopia jest sprawdzana, zanim oryginał trafi do Kosza.",
      path: ["Dysk", "2023", "IMG_2841.HEIC"],
    },
  },
  pathLabel: "Gdzie trafia plik",
  linked: {
    title: "Następnym razem wystarczy jedno kliknięcie.",
    points: [
      {
        title: "Powiąż album z folderem",
        text: "Porządkowanie zacznie się wtedy od razu, bez wybierania folderu. Pokaż, gdzie trzymasz foldery, a Mediafold podpowie ten o nazwie albumu. Jeden przycisk eksportuje wszystkie powiązane albumy.",
      },
      {
        title: "Eksport nie przerywa Ci pracy",
        text: "Albumy eksportują się w tle. Przeglądaj inne, dodawaj kolejne albo otwórz inny tryb. Kółko na pasku narzędzi pokazuje postęp, a Ty możesz anulować jeden album lub wszystkie.",
      },
    ],
    exports: {
      title: "Eksportowanie albumów",
      albums: [
        { state: "done", name: "Rodzina", detail: "Wyeksportowano 128 z 128", folder: "Obrazy/Rodzina" },
        { state: "running", name: "Pies", detail: "27 z 42", folder: "Obrazy/Zwierzęta/Pies" },
        { state: "waiting", name: "Góry", detail: "Czeka, 96 elementów", folder: "Obrazy/Góry" },
      ],
    },
  },
  safetyTitle: "Oryginały są najważniejsze.",
  safetyLead: "Tych zdjęć nie da się zrobić drugi raz. Mediafold tak je traktuje.",
  safety: [
    {
      title: "Skanowanie niczego nie zmienia",
      text: "Aplikacja najpierw tylko czyta. Widzisz każdą planowaną zmianę w plikach i każda czeka na Twoją zgodę.",
    },
    { title: "Żaden plik nie znika na zawsze", text: "Przeniesione i zastąpione oryginały trafiają do Kosza, a kiedy go opróżnić, decydujesz Ty." },
    {
      title: "Nazwy nie wchodzą sobie w drogę",
      text: "Gdy nazwa jest zajęta, porządkowany plik dostaje numer, a plik, który już jest na dysku, zostaje bez zmian.",
    },
    {
      title: "Możesz przerwać w każdej chwili",
      text: "Gotowe pliki zostają na miejscu. Przenoszenie pliku przerwane w drodze na dysk jest wycofywane.",
    },
  ],
  receipt: {
    title: "Zanim oryginał trafi do Kosza",
    checks: ["Rozmiar", "Daty", "Flagi", "Atrybuty rozszerzone", "Zawartość, przez SHA-256"],
    done: "Kopia jest zgodna",
  },
  privacyTitle: "Nie wie, kim jesteś.",
  privacyLead:
    "Mediafold niczego nie zbiera i nie wymaga konta. Łączy się z siecią tylko po to, żeby sprawdzić, czy jest nowa wersja, i tylko za Twoją zgodą. Ta strona też nie ma analityki.",
  permissions: [
    {
      name: "Zdjęcia",
      text: "Tylko do eksportu ze Zdjęć iCloud. Zdjęcia, które są jeszcze w iCloud, pobiera macOS. Dwa pozostałe tryby działają bez tego dostępu.",
    },
    {
      name: "Foldery",
      text: "Mediafold pracuje w folderach, które wskażesz, a resztę dysku zostawia w spokoju.",
    },
    {
      name: "Powiadomienia",
      text: "Jedna wiadomość po przeniesieniu na dysk i jedna po eksporcie, jeśli jesteś wtedy w innej aplikacji. Bez nich wszystko działa tak samo.",
    },
  ],
  beforeTitle: "Przeczytaj, zanim zainstalujesz.",
  facts: [
    {
      title: "Zmienia albumy w Zdjęciach",
      text: "Wyeksportowany element opuszcza swój album i trafia do nowego, o tej samej nazwie z „_exported” na końcu. Zostaje w Twojej bibliotece.",
    },
    {
      title: "Naprawy daty nie da się cofnąć",
      text: "Daty zmieniają się w Twoim pliku, a nie w kopii. Najpierw widzisz starą i nową datę, więc sprawdź je, jeśli zegar aparatu był źle ustawiony.",
    },
    {
      title: "Może konwertować pliki",
      text: "Obrazy HEIC mogą stać się plikami JPEG, a stare formaty filmów MP4 lub MOV. Jedno i drugie można wyłączyć. Oryginały zostają, chyba że wybierzesz inaczej.",
    },
    {
      title: "Z niektórymi filmami sobie nie poradzi",
      text: "macOS nie odczytuje formatów takich jak MKV, WMV i FLV. Mediafold może je ułożyć według dat z Findera, ale ich nie przekonwertuje.",
    },
    {
      title: "Wysuń dysk, zanim go odłączysz",
      text: "Gdy dysk zniknie, przenoszenie się zatrzyma, a pliki jeszcze nieprzeniesione zostaną na miejscu. Na dysku może zostać niedokończona kopia.",
    },
    {
      title: "Pyta, zanim coś zaktualizuje",
      text: "Za Twoją zgodą Mediafold raz dziennie sprawdza, czy jest nowa wersja. Nic się nie zainstaluje, dopóki nie potwierdzisz.",
    },
  ],
  installTitle: "Zacznij od jednego albumu.",
  installButton: (version) => `Pobierz Mediafold ${version}`,
  installFine: "macOS 26 lub nowszy. Po polsku i po angielsku.",
  notarized: "Notaryzowane przez Apple.",
  homebrew: {
    label: "Albo przez Homebrew",
    copy: "Kopiuj",
    copied: "Skopiowano",
    step: "Homebrew zrobi to za Ciebie.",
  },
  steps: [
    "Rozpakuj pobrany plik i przenieś Mediafold do folderu Aplikacje.",
    "Otwórz aplikację i zezwól na dostęp do Zdjęć albo kontynuuj bez niego.",
    "Wybierz mały album lub folder i zobacz, co znajdzie.",
  ],
  credits: "Aktualizacje dostarcza Sparkle. Mediafold nie jest powiązany z Apple.",
  licence: "Licencja MIT",
};
