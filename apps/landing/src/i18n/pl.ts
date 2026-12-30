import type { Copy } from "./copy";

export const pl: Copy = {
  lang: "pl",
  path: "/pl/",
  title: "Mediafold: każde zdjęcie w swoim roku",
  description:
    "Darmowa aplikacja na Maca, która kopiuje zdjęcia i filmy z iCloud, naprawia ich daty, układa je w folderach według lat i przenosi na dysk. Wypróbuj na tej stronie.",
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
    lead: "Mediafold kopiuje zdjęcia i filmy z iCloud, naprawia ich daty i układa je w zwykłych folderach, które otworzysz bez żadnej dodatkowej aplikacji.",
    download: "Pobierz na Maca",
    source: "Kod na GitHubie",
    fine: "Za darmo, na licencji MIT. Wymaga macOS 26 lub nowszego.",
  },
  notYet: "Jeszcze niedostępne",
  demo: {
    label: "Wypróbuj: wyeksportuj album i zobacz go ułożonego według lat",
    home: "Start",
    albums: "Albumy",
    albumNames: ["Rodzina", "Góry", "Urodziny", "Pies", "Zrzuty ekranu"],
    summary: "11 zdjęć, 1 film",
    organize: "Eksportuj",
    startOver: "Od nowa",
    library: "Zdjęcia w albumie",
    photo: "Zdjęcie, rok w pliku:",
    video: "Film, rok w pliku:",
    wrongYear: "Jeden plik ma zły rok: 2025.",
    emptied: "Nie ma już nic do wyeksportowania",
    emptiedDetail: "Wszystkie 12 plików jest w archiwum.",
    archive: "Archiwum",
    empty: "Pusty",
    counts: { "2019": "4 pliki", "2023": "3 pliki", "2023/Videos": "1 plik", "2024": "4 pliki" },
    corrected: "W jednym pliku był rok 2025. Starsza data w nim to 2019.",
    organized: "Wyeksportowano. 2019: 4 pliki. 2023: 3 pliki. 2023/Videos: 1 plik. 2024: 4 pliki.",
    startedOver: "Wszystkie 12 plików wróciło do albumu.",
    inTheApp: "W aplikacji to osobne kroki: eksport, naprawa dat, porządkowanie. Aplikacja pyta o zgodę, zanim naprawi daty lub przeniesie pliki.",
  },
  workflowsTitle: "Z iCloud do folderów na Macu albo na dysku.",
  workflowsLead: "Trzy tryby. Użyj ich po kolei albo tylko tego, którego potrzebujesz.",
  workflows: {
    export: {
      name: "Eksport ze Zdjęć iCloud",
      title: "Skopiuj album z iCloud",
      text: "Wybierz album, przejrzyj go i skopiuj do folderu na Macu. Jeśli chcesz, od razu z podziałem na lata. Pliki nie są ponownie kompresowane.",
      detail:
        "Razem ze zdjęciami skopiujesz filmy Live Photo i oryginały RAW. Edytowane zdjęcie eksportuje się z poprawkami, chyba że wybierzesz oryginał. Wszystko zostaje też w bibliotece.",
      path: ["Eksport", "2023", "IMG_2841.HEIC"],
    },
    local: {
      name: "Porządkowanie plików",
      title: "Zrób porządek w folderze",
      text: "Wskaż dowolny folder. Mediafold znajdzie błędne daty, stare formaty filmów i pliki w złym roku, a potem pokaże, co by zmienił.",
      detail: "Ustawia najstarszą prawidłową datę, jaką znajdzie. Zdjęcia trafiają do folderu roku, a filmy do osobnego folderu w środku.",
      path: ["Archiwum", "2023", "Videos", "IMG_2907.MOV"],
    },
    drive: {
      name: "Przenoszenie na dysk zewnętrzny",
      title: "Przenieś na dysk",
      text: "Przenosi uporządkowane pliki na dysk zewnętrzny i zachowuje te same foldery. Pliki, które trzeba jeszcze poprawić, zostają na miejscu, a Ty widzisz dlaczego.",
      detail: "Każda kopia jest sprawdzana, zanim oryginał trafi do Kosza.",
      path: ["Dysk", "2023", "IMG_2841.HEIC"],
    },
  },
  pathLabel: "Gdzie trafia plik",
  linked: {
    title: "Następny eksport jednym kliknięciem.",
    points: [
      {
        title: "Powiąż album z folderem",
        text: "Eksport zacznie się wtedy od razu, bez wybierania folderu. Pokaż, gdzie trzymasz foldery, a Mediafold podpowie ten o nazwie albumu. Jeden przycisk eksportuje wszystkie powiązane albumy.",
      },
      {
        title: "Podczas eksportu możesz robić coś innego",
        text: "Albumy eksportują się w tle. Możesz przeglądać inne, dodawać kolejne albo otworzyć inny tryb. Kółko na pasku narzędzi pokazuje postęp. Możesz anulować jeden album albo wszystkie.",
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
  safetyTitle: "Co się dzieje z oryginałami",
  safetyLead: "Oryginał trafia do Kosza dopiero po sprawdzeniu kopii.",
  safety: [
    {
      title: "Skanowanie niczego nie zmienia",
      text: "Aplikacja tylko czyta pliki. Potem pokazuje każdą planowaną zmianę i nic nie robi, dopóki nie potwierdzisz.",
    },
    { title: "Aplikacja nie kasuje plików na stałe", text: "Przeniesione i zastąpione oryginały trafiają do Kosza. Ty decydujesz, kiedy go opróżnić." },
    {
      title: "Pliki o tej samej nazwie się nie nadpisują",
      text: "Gdy nazwa jest zajęta, porządkowany plik dostaje numer. Plik, który już jest na dysku, zostaje bez zmian.",
    },
    {
      title: "Możesz przerwać w każdej chwili",
      text: "Gotowe pliki zostają tam, gdzie trafiły. Jeśli jakiś plik właśnie kopiował się na dysk, niedokończona kopia zostanie usunięta.",
    },
  ],
  receipt: {
    title: "Zanim oryginał trafi do Kosza",
    checks: ["Rozmiar", "Daty", "Flagi", "Atrybuty rozszerzone", "Zawartość, przez SHA-256"],
    done: "Kopia jest zgodna",
  },
  privacyTitle: "Bez konta i bez zbierania danych",
  privacyLead:
    "Mediafold niczego nie zbiera i nie wymaga konta. Łączy się z siecią tylko po to, żeby sprawdzić i pobrać nową wersję, i tylko za Twoją zgodą. Ta strona też nie ma analityki.",
  permissions: [
    {
      name: "Zdjęcia",
      text: "Tylko do eksportu ze Zdjęć iCloud. Zdjęcia, które są jeszcze w iCloud, pobiera macOS. Dwa pozostałe tryby działają bez tego dostępu.",
    },
    {
      name: "Foldery",
      text: "Mediafold pracuje w folderach, które wskażesz, i nie rusza reszty dysku.",
    },
    {
      name: "Powiadomienia",
      text: "Jedno powiadomienie po przeniesieniu na dysk. Po eksporcie tylko wtedy, gdy jesteś w innej aplikacji. Bez nich wszystko działa tak samo.",
    },
  ],
  beforeTitle: "Przeczytaj, zanim zainstalujesz.",
  facts: [
    {
      title: "Zmienia albumy w Zdjęciach",
      text: "Wyeksportowany element znika ze swojego albumu i trafia do nowego, o tej samej nazwie z „_exported” na końcu. Zostaje w Twojej bibliotece.",
    },
    {
      title: "Naprawy daty nie da się cofnąć",
      text: "Daty zmieniają się w Twoim pliku, a nie w kopii. Najpierw zobaczysz starą i nową datę. Sprawdź je, jeśli zegar aparatu był źle ustawiony.",
    },
    {
      title: "Może konwertować pliki",
      text: "Obrazy HEIC może zamienić na JPEG, a filmy w starych formatach na MP4 lub MOV. Jedno i drugie można wyłączyć. Oryginały zostają, chyba że zmienisz to w ustawieniach.",
    },
    {
      title: "Nie każdy film da się przekonwertować",
      text: "macOS nie odczytuje formatów takich jak MKV, WMV i FLV. Mediafold może jednak ułożyć takie pliki według dat z Findera.",
    },
    {
      title: "Wysuń dysk, zanim go odłączysz",
      text: "Gdy dysk się rozłączy, przenoszenie się zatrzyma, a pozostałe pliki zostaną na miejscu. Na dysku może zostać niedokończona kopia.",
    },
    {
      title: "Pyta, zanim się zaktualizuje",
      text: "Za Twoją zgodą Mediafold raz dziennie sprawdza, czy jest nowa wersja. Nic się nie zainstaluje, dopóki nie potwierdzisz.",
    },
  ],
  installTitle: "Zacznij od jednego albumu.",
  installButton: (version) => `Pobierz Mediafold ${version}`,
  installFine: "macOS 26 lub nowszy. Po polsku i po angielsku.",
  notarized: "Aplikacja notaryzowana przez Apple.",
  homebrew: {
    label: "Albo przez Homebrew",
    copy: "Kopiuj",
    copied: "Skopiowano",
    step: "Homebrew zrobi to za Ciebie.",
  },
  steps: [
    "Rozpakuj pobrany plik i przenieś Mediafold do folderu Aplikacje.",
    "Otwórz aplikację i zezwól na dostęp do Zdjęć albo przejdź dalej bez niego.",
    "Wybierz mały album lub folder i zobacz, co znajdzie aplikacja.",
  ],
  credits: "Aktualizacje dostarcza Sparkle. Mediafold nie jest powiązany z Apple.",
  licence: "Licencja MIT",
};
