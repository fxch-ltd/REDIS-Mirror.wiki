# Redis Mirror Community Edition Documentation - GitHub Wiki Import Guide

This directory contains comprehensive documentation for the Redis Mirror Community Edition, structured for GitHub wiki. Follow these instructions to import the documentation to your GitHub repository's wiki.

## Prerequisites

1. A GitHub repository where you want to host the wiki
2. Git installed on your local machine
3. Basic familiarity with Git commands

## Step 1: Enable Wiki for Your Repository

1. Go to your GitHub repository
2. Click on the "Settings" tab
3. Scroll down to the "Features" section
4. Check the box next to "Wiki" to enable it
5. Click "Save changes"

## Step 2: Clone the Wiki Repository

GitHub wikis are separate Git repositories. You need to clone the wiki repository to your local machine:

```bash
# Replace YourUsername and YourRepository with your actual username and repository name
git clone https://github.com/YourUsername/YourRepository.wiki.git
```

## Step 3: Copy Documentation Files

1. Copy all the files and directories from this `wiki_ce/` directory to the cloned wiki repository:

```bash
# Assuming you're in the directory containing the wiki_ce/ folder
cp -r wiki_ce/* /path/to/YourRepository.wiki/
```

2. The directory structure should be preserved:
   - `Home.md` - The landing page for your wiki
   - `_Sidebar.md` - The sidebar navigation
   - `_Footer.md` - The footer for all pages
   - `Overview/` directory with Introduction.md, Core-Concepts.md, and Business-Benefits.md
   - `Models/` directory with 1-1-Off-Exchange-Model.md and Model-Comparison.md
   - `Integration/` directory with integration guide files
   - `Workflow/` directory with workflow documentation files
   - `Reference/` directory with reference files
   - `Appendix/` directory with appendix files

## Step 4: Commit and Push to GitHub

1. Add all files to Git:
```bash
cd /path/to/YourRepository.wiki
git add .
```

2. Commit the changes:
```bash
git commit -m "Add Redis Mirror Community Edition documentation"
```

3. Push to GitHub:
```bash
git push origin master
```

## Step 5: Verify the Wiki

1. Go to your GitHub repository
2. Click on the "Wiki" tab
3. Verify that all pages are displaying correctly
4. Check that the Mermaid diagrams are rendering properly (GitHub wikis support Mermaid diagrams)
5. Test all navigation links to ensure they work correctly

## Additional Tips

1. **Image Handling**: If your documentation includes images (besides Mermaid diagrams):
   - Create an `images/` directory in the wiki repository
   - Add your images to this directory
   - Update image references in your Markdown files to point to the correct location

2. **Mermaid Diagrams**: GitHub wikis support Mermaid diagrams natively, so they should render correctly as-is.

3. **Wiki Order**: GitHub wikis display pages in alphabetical order by default. The sidebar navigation (`_Sidebar.md`) we've created will override this and provide a logical navigation structure.

4. **Folder Structure Limitation**: GitHub wikis can have subfolder structure (as we've used), but in the wiki UI, it flattens the structure. However, the navigation links we've set up will still work correctly.

5. **Search**: GitHub wikis have built-in search functionality that will index all your documentation.

6. **Editing**: Once the wiki is set up, you can edit pages directly on GitHub or by cloning the wiki repository, making changes locally, and pushing them back to GitHub.

## Troubleshooting

1. **Missing Pages**: If some pages are not showing up, check that they were copied correctly and that the file names match the links in the navigation.

2. **Broken Links**: If links are not working, check that the file paths in the links match the actual file paths in the wiki repository.

3. **Mermaid Diagrams Not Rendering**: If Mermaid diagrams are not rendering, check that the syntax is correct and that GitHub supports the specific Mermaid syntax you're using.

4. **Sidebar Not Showing**: If the sidebar is not showing, check that the `_Sidebar.md` file is in the root of the wiki repository and that the syntax is correct.

5. **Footer Not Showing**: If the footer is not showing, check that the `_Footer.md` file is in the root of the wiki repository and that the syntax is correct.

## Community Edition Features

The Redis Mirror Community Edition focuses on:

1. The 1:1 Off-Exchange Model
2. Stream-writeable replica configuration with special ACL rules
3. Simplified deployment architecture

For more details on the Community Edition features and limitations, see the [Model Comparison](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Models-Model-Comparison) document.

## Contact

If you encounter any issues with the documentation or have questions about Redis Mirror Community Edition, please refer to the [FAQ](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Appendix-FAQ) or contact the Redis Mirror team.