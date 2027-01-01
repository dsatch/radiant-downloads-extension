# Downloads for Radiant

Limits who can open a file in a Radiant CMS site: anyone, anyone signed in, or only readers in some groups.

This is the `rails8` branch, for Radiant on Rails 8. The gem is `radiant_downloads`. The old extension is in `legacy/`, unchanged, at the version the NZFFA and Specialty Timbers NZ sites run (9a5bb38).

The old extension had a library of its own, under Readers. This one adds limits to the [assets extension](https://github.com/dsatch/radiant-clipped-extension), so a site has one library.

## What it does

- **"Who can open this file?"** is asked when a file is uploaded, on a page's form or the Assets tab. It's always open to anyone unless someone chooses otherwise, on pages for some groups too.
- **On the page form**, each file says who can open it, and can be changed there. It's saved with the page. A note shows if some of the page's readers can't open the file.
- **"Only administrators and designers"** is for a file such as a list of people. Only they can choose it, see the file in the Assets tab, or open it.
- **The limit belongs to the file**, wherever it's used, and covers its thumbnails.
- **A visitor who follows a link** to a limited file is asked to sign in, then gets it. A reader in none of its groups is told which groups can open it. A picture they can't open just isn't shown.
- **In the Assets tab**, limited files are marked, and there's a filter for them.
- **Radius tags**: `r:group:downloads:each`, `r:reader:downloads:each` and the `r:download` tags are listed under Available Tags on the page form.
- **A group's files**, in the page editor's **Add from the site** menu, lists them without writing tags. It needs the [CKEditor extension](https://github.com/dsatch/radiant-ck_editor_filter-extension).

A limited picture doesn't show in emails, as nobody is signed in there.

## Who can limit files

Administrators and designers can limit any file to any group. Any other Radiant user, such as a group admin with the [page permissions extension](https://github.com/dsatch/radiant-page_reader_group_permissions-extension):

- is shown only the files their reader can open, and those they uploaded;
- can limit files they uploaded, to groups they're in or the groups of a page they can edit;
- can't change a file an administrator has limited to another group.

## Installing

It needs the [reader](https://github.com/dsatch/radiant-reader-extension) and assets extensions.

    gem "radiant_downloads", github: "dsatch/radiant-downloads-extension", branch: "rails8"

Then copy and run its migration. The web server needs nothing special: the old nginx rule for `/secure_downloads/` can go. Files must not also be in the site's `public` folder, where the web server would send them to anyone.

If a file was open to anyone, a copy can stay in browsers and caches for up to five minutes after it's limited. If its group is deleted, a file stays closed until someone chooses again.

## Moving an old site

The `downloads` table is kept. Bring in the files from the old site's `secure_downloads` folder:

    bundle exec rake "radiant_downloads:import_files[/path/to/old/secure_downloads]"

Each becomes an asset with the same groups. One with no groups was for anyone signed in, and still is. It leaves the old files alone, lists any that are missing, and can be run again. Old addresses, such as `/downloads/12`, lead to the new ones.

## Changes from the old extension

- Who can add, change and limit files is described above.
- `r:reader:downloads`, its `if_` and `unless_` tags, and finding a download by `title` failed. They work now.
- An `id` in an `r:download` tag is an old download's number. For any other file use `r:asset:link`.
- A group's or reader's list leaves out pictures, unless they were downloads on the old site.
- PDFs, pictures and text open in the browser, where everything was downloaded.

## Tests

    bundle exec rake

They use a temporary SQLite database. To run them on MySQL, make an empty database each time and name it in `TEST_DATABASE_URL`, such as `trilogy://root@127.0.0.1/downloads_test`.

## Acknowledgements

William Ross of spanner ltd wrote the original. Benny Degezelle worked on it after that. Rails 8 version by Dean Satchell.

Released by its author under the same terms as Rails and Radiant, which is the MIT licence.

## Licence

MIT. See [LICENSE](LICENSE).
