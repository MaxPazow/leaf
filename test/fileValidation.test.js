import test from "node:test";
import assert from "node:assert/strict";
import { MAX_FILE_SIZE, validateDocxFile } from "../src/fileValidation.js";

test("accepts a normal DOCX filename case-insensitively", () => {
  assert.equal(validateDocxFile({ name: "Notes.DOCX", size: 2048 }), null);
});

test("rejects unsupported, empty, and oversized files", () => {
  assert.match(validateDocxFile({ name: "notes.pdf", size: 2048 }), /isn’t a DOCX/);
  assert.match(validateDocxFile({ name: "notes.docx", size: 0 }), /empty/);
  assert.match(
    validateDocxFile({ name: "notes.docx", size: MAX_FILE_SIZE + 1 }),
    /larger than 50 MB/,
  );
});
