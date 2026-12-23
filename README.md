# template-repository

A template for a new GitHub repository.
It gives the repository the files that most projects need, and the labels for the conventional commit types.

## What it contains

- `LICENSE`, `CITATION.cff`, `CHANGELOG.md` and `.gitignore`.
- Issue forms and discussion forms in `.github/`.
- `.github/dependabot.yml`, which keeps the GitHub Actions of the repository up to date.
- `.github/workflows/lock-closed.yml`, which locks closed threads after a week of silence.
- `.github/labels.yml`, the label set: one `Type` label for each conventional commit type, and `Priority`, `Difficulty` and `Status` labels.

## Placeholders

Some files hold placeholders between double percent signs, such as `%%name%%` and `%%author%%`.
Replace each one after you create a repository from the template.
`LICENSE` and `CITATION.cff` carry the author, the year and the release date.
`.github/FUNDING.yml` has an empty `github:` line for your sponsors page.

## Labels

`.github/labels.yml` lists the labels, but GitHub does not apply a file of labels by itself.
Create them with the GitHub CLI, for example:

```bash
yq -o=json '.' .github/labels.yml |
  jq -r '.[] | [.name, .color, .description] | @tsv' |
  while IFS=$'\t' read -r name color description; do
    gh label create "${name}" --color "${color}" --description "${description}" --force
  done
```

## Licence

[MIT](https://github.com/mcanouil/template-repository?tab=MIT-1-ov-file#readme).
