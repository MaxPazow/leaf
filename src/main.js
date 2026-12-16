import DOMPurify from "dompurify";
import mammoth from "mammoth/mammoth.browser";
import { validateDocxFile } from "./fileValidation.js";
import "./styles.css";

const app = document.querySelector("#app");

app.innerHTML = `
  <main class="app-shell">
    <header class="app-header">
      <div class="brand">
        <svg aria-hidden="true" viewBox="0 0 32 32">
          <path d="M25.7 5.1C17.8 5.3 10.3 8.8 7.4 14.7c-1.7 3.5-.8 7.5 2.3 9.3 3.2 1.9 7.5.5 9.1-3.1 1.9-4.4.8-8.5 6.9-15.8Z" />
          <path d="M6.5 26.7c2.8-6.3 7.7-10.7 14.8-14.2" />
        </svg>
        <div>
          <h1>Leaf</h1>
          <p>Open a DOCX. Read it beautifully.</p>
        </div>
      </div>
      <p class="privacy-note">
        <svg aria-hidden="true" viewBox="0 0 24 24">
          <rect x="5" y="10" width="14" height="10" rx="2" />
          <path d="M8.5 10V7.5a3.5 3.5 0 0 1 7 0V10" />
        </svg>
        Your document stays on this Mac.
      </p>
    </header>

    <section class="open-view" id="open-view" aria-label="Open a DOCX">
      <button class="drop-zone" id="drop-zone" type="button">
        <span class="file-icon" aria-hidden="true">
          <svg viewBox="0 0 48 48">
            <path d="M12 5h15l9 9v29H12z" />
            <path d="M27 5v10h9" />
          </svg>
        </span>
        <span class="choose-label">Choose a DOCX</span>
        <span class="drag-label">or drag one here</span>
      </button>
      <input id="file-input" type="file" accept=".docx,application/vnd.openxmlformats-officedocument.wordprocessingml.document" hidden />
      <p class="error-message" id="error-message" role="alert" hidden></p>
    </section>

    <section class="reader-view" id="reader-view" hidden aria-live="polite">
      <div class="reader-bar">
        <div class="file-name-wrap">
          <svg aria-hidden="true" viewBox="0 0 24 24">
            <path d="M6 2h8l5 5v15H6z" />
            <path d="M14 2v6h5" />
          </svg>
          <span class="file-name" id="file-name"></span>
        </div>
        <button class="open-another" id="open-another" type="button">Open another</button>
      </div>
      <div class="document-stage">
        <article class="document-page" id="document-page" aria-label="Rendered document"></article>
      </div>
    </section>
  </main>
`;

const openView = document.querySelector("#open-view");
const readerView = document.querySelector("#reader-view");
const dropZone = document.querySelector("#drop-zone");
const fileInput = document.querySelector("#file-input");
const errorMessage = document.querySelector("#error-message");
const fileName = document.querySelector("#file-name");
const documentPage = document.querySelector("#document-page");
const openAnother = document.querySelector("#open-another");

function showError(message) {
  errorMessage.textContent = message;
  errorMessage.hidden = false;
  dropZone.classList.remove("is-loading");
  dropZone.disabled = false;
}

function resetError() {
  errorMessage.textContent = "";
  errorMessage.hidden = true;
}

function returnToOpenView() {
  fileInput.value = "";
  documentPage.replaceChildren();
  readerView.hidden = true;
  openView.hidden = false;
  document.title = "Leaf — Local DOCX viewer";
  resetError();
  dropZone.focus();
}

async function openDocument(source) {
  resetError();

  const validationError = validateDocxFile(source);
  if (validationError) {
    showError(validationError);
    return;
  }

  dropZone.classList.add("is-loading");
  dropZone.disabled = true;

  try {
    const arrayBuffer = await source.arrayBuffer();
    const result = await mammoth.convertToHtml(
      { arrayBuffer },
      {
        includeDefaultStyleMap: true,
        ignoreEmptyParagraphs: false,
        styleMap: [
          "p[style-name='Title'] => h1.document-title:fresh",
          "p[style-name='Subtitle'] => p.document-subtitle:fresh"
        ]
      },
    );

    const cleanHtml = DOMPurify.sanitize(result.value, {
      USE_PROFILES: { html: true },
      FORBID_TAGS: ["form", "input", "button", "textarea", "select", "iframe", "object", "embed"],
      FORBID_ATTR: ["style", "onerror", "onload"],
    });

    if (!cleanHtml.trim()) {
      throw new Error("The document did not contain any readable content.");
    }

    documentPage.innerHTML = cleanHtml;
    fileName.textContent = source.name;
    openView.hidden = true;
    readerView.hidden = false;
    document.title = `${source.name} — Leaf`;
    window.scrollTo({ top: 0, behavior: "instant" });
  } catch (error) {
    console.error("Could not render DOCX:", error);
    showError(
      error instanceof Error && error.message.includes("readable content")
        ? error.message
        : "That file couldn’t be opened. It may be damaged or password-protected.",
    );
  } finally {
    dropZone.classList.remove("is-loading");
    dropZone.disabled = false;
  }
}

function openFilePicker() {
  const nativePicker = window.webkit?.messageHandlers?.leafOpenDocument;
  if (nativePicker) {
    nativePicker.postMessage(null);
    return;
  }
  fileInput.click();
}

window.leafOpenDocumentFromNative = async ({ name, base64 }) => {
  try {
    const binary = atob(base64);
    const bytes = Uint8Array.from(binary, (character) => character.charCodeAt(0));
    await openDocument({
      name,
      size: bytes.byteLength,
      arrayBuffer: async () => bytes.buffer,
    });
  } catch (error) {
    console.error("Could not receive native DOCX:", error);
    showError("That file couldn’t be opened. It may be damaged or password-protected.");
  }
};

dropZone.addEventListener("click", openFilePicker);
fileInput.addEventListener("change", () => openDocument(fileInput.files[0]));
openAnother.addEventListener("click", returnToOpenView);

for (const eventName of ["dragenter", "dragover"]) {
  dropZone.addEventListener(eventName, (event) => {
    event.preventDefault();
    dropZone.classList.add("is-dragging");
  });
}

for (const eventName of ["dragleave", "drop"]) {
  dropZone.addEventListener(eventName, (event) => {
    event.preventDefault();
    dropZone.classList.remove("is-dragging");
  });
}

dropZone.addEventListener("drop", (event) => openDocument(event.dataTransfer.files[0]));

window.addEventListener("dragover", (event) => event.preventDefault());
window.addEventListener("drop", (event) => event.preventDefault());
