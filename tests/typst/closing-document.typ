// Expect: with no closing data, the closing page still shows the rights that the document gives.
= Chapter

Body.

#kit-closing-document(rights: ([© 2026 Ada #metadata(none) <copyright>], none, [CC BY 4.0]), settings: (level: 2))
#context {
  assert.eq(query(<copyright>).len(), 1, message: "the closing page has no rights")
  assert.eq(query(heading).len(), 1, message: "a document with no closing data has no closing heading")
}
