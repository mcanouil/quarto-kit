#let person = (
  name: "Ana Author",
  orcid: none,
  email: none,
  url: none,
  degrees: none,
  note: none,
  photo: none,
  affiliations: (),
  marks: (corresponding: "Corresponding author", equal: none, deceased: none),
  roles: (),
)

#kit-author-grid((person,), (:))

#context assert(
  query(image).any(it => it.alt == "Corresponding author"),
  message: "the envelope beside the name has no alternative text",
)
