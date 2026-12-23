// Expect: with dividers for unnumbered chapters, generated back matter starts a page with no divider.
#set heading(numbering: "1")
#show: kit-chapters.with(settings: (
  dividers: true,
  divider: (unnumbered: true),
))

= Chapter
#kit-chapter-end()

Body.

#kit-citation-data.update((
  title: "Citation",
  label: "Cite as:",
  body: [Entry <entry>],
))
#kit-citation-section()
#context {
  let title = query(selector(heading).before(here())).last()
  assert.eq(title.body, [Citation])
  assert.eq(
    locate(<entry>).page(),
    title.location().page(),
    message: "the citation has a divider page",
  )
}

#kit-credit-table("Credit", ("Role", "Ada"), (("Writing", "Lead"),))
#context assert.eq(
  query(table).last().location().page(),
  query(heading).last().location().page(),
  message: "the credit table has a divider page",
)
