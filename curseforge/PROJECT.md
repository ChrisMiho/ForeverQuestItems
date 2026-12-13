# CurseForge project form

Everything to paste into the "Create a project" form, in the order the form
asks for it. Fields CurseForge words differently are easy to match by meaning.

## Basics

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Project type | Addons |
| Name | `Why Do I Have This Item?` |
| Summary | `Shows which quest every quest item in your bags and bank is for, and which ones are safe to destroy.` |
| Main category | Quests & Leveling |
| Additional categories | Bags & Inventory |
| License | GNU General Public License version 3 (GPLv3) |
| Language | English |

The summary is 100 characters. If the name with a question mark is refused or
the web address comes out oddly, use `WhyDoIHaveThisItem`.

## Logo

Upload `images/logo.png` (400 x 400).

## Description

Paste the whole of `description.md` into the description box, with the editor
switched to Markdown. Its images load from this GitHub repository, so they show
up without uploading anything.

If CurseForge refuses images from another site, upload the four files in
`images/` to the project's image gallery first, then replace each
`https://raw.githubusercontent.com/...` address in the description with the
address CurseForge gives that image.

## Images for the gallery

Upload in this order. The first is the one shown in search results.

| File | Title | Description |
|---|---|---|
| `images/01-bags.png` | Every quest item says which quest it is for | A real bag: numbers on the items of quests in the log, marks on the rest. |
| `images/04-how-it-works.png` | How it works | Quests get a number, their items carry it, the rest get a mark. |
| `images/02-marks.png` | What the marks mean | The full key: X to destroy, ! to keep, ? for no data. |
| `images/03-checklist.png` | The checklist | Every quest with its items and where they are. |

## Links

| Field | Value |
|---|---|
| Source | `https://github.com/ChrisMiho/WhyDoIHaveThis` |
| Issues | `https://github.com/ChrisMiho/WhyDoIHaveThis/issues` |
| Wiki | leave empty |

## Relations (on the file, or under project settings)

| Addon | Relation | Why |
|---|---|---|
| [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) | **Required dependency** | The quest database. The CurseForge app then installs it with the addon and keeps it updated by itself. |
| [Questie](https://www.curseforge.com/wow/addons/questie) | Optional dependency | Adds seasonal event information. |
| [Bagnon](https://www.curseforge.com/wow/addons/bagnon) | Optional dependency | Numbers on Bagnon's buttons, and its memory of the bank. |

QuestieDB is required, not bundled. It stays its own addon with its own
updates, so players get its newest quest data without a new release of this
addon. This is how Questie itself lists it.

Set the relations by hand for the first file. After automatic uploads are
switched on, `.pkgmeta` sets them on every release (`required-dependencies`
and `optional-dependencies`).

## The first file

Upload the plain zip from the latest GitHub release
(`WhyDoIHaveThisItem-<version>-forever.zip` from
https://github.com/ChrisMiho/WhyDoIHaveThis/releases/latest). Do not upload the
one ending in `-with-QuestieDB.zip`: on CurseForge QuestieDB is a required
dependency and must not be bundled.

| Field | Value |
|---|---|
| Display name | the version, for example `v1.0.2` |
| Release type | Release |
| Game version | the World of Warcraft: Forever version that matches Interface 16001 |
| Changelog | the matching section of `CHANGELOG.md`, type Markdown |

## After the project exists: automatic uploads

Once the project is approved, releases can go to CurseForge by themselves. The
release workflow already passes the key to the packager; it only needs these
two things from you, and uploads nothing until both are there.

1. **Project ID.** It is on the project's page ("Project ID", a number). Add
   this line to `WhyDoIHaveThisItem.toc`, below `## Version`:

   ```
   ## X-Curse-Project-ID: <the number>
   ```

2. **API token.** On CurseForge, create one under your account's API tokens.
   In the GitHub repository go to Settings, Secrets and variables, Actions, and
   add a repository secret named `CF_API_KEY` with the token as its value.

From then on, pushing a version tag publishes to GitHub and CurseForge
together. Check the first automatic upload by hand: the packager has to
recognise the Forever game version, and the first run is the test of that.
