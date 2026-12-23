// Expect: the name of an affiliation links to its URL, on a line of its own and beside its places.
#let author = (
  name: "Ada",
  url: none,
  orcid: none,
  email: none,
  photo: none,
  degrees: none,
  note: none,
  marks: (corresponding: none, equal: none, deceased: none),
  affiliations: (
    (
      name: "Institute",
      department: "Statistics",
      city: none,
      country: none,
      url: "https://example.org",
      number: 1,
    ),
    (
      name: "Laboratory",
      department: none,
      city: none,
      country: none,
      url: none,
      number: 2,
    ),
  ),
)
#kit-title-block((title: [Title], authors: (author,)))
#kit-affiliation-line(author.affiliations.first(), places: false)
#context {
  let links = query(link).filter(it => it.dest == "https://example.org")
  assert.eq(links.map(it => it.body), ([Institute], [Institute]))
}
