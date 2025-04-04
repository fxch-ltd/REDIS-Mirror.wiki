#!/bin/bash

# Redis Mirror Community Edition Documentation - GitHub Wiki Import Script
# This script automates the process of importing the Redis Mirror Community Edition documentation to a GitHub wiki.

# Display script header
echo "====================================================="
echo "Redis Mirror Community Edition - GitHub Wiki Import Script"
echo "====================================================="
echo ""

# Check if required commands are available
for cmd in git; do
    if ! command -v $cmd &> /dev/null; then
        echo "Error: $cmd is required but not installed. Please install it and try again."
        exit 1
    fi
done

# Get repository information
read -p "Enter your GitHub username: " github_username
read -p "Enter your repository name: " repo_name

# Confirm information
echo ""
echo "You entered:"
echo "  GitHub Username: $github_username"
echo "  Repository Name: $repo_name"
echo ""
read -p "Is this correct? (y/n): " confirm

if [[ $confirm != "y" && $confirm != "Y" ]]; then
    echo "Import cancelled. Please run the script again with the correct information."
    exit 1
fi

# Create temporary directory
temp_dir=$(mktemp -d)
echo "Created temporary directory: $temp_dir"

# Clone wiki repository
wiki_url="https://github.com/$github_username/$repo_name.wiki.git"
echo "Cloning wiki repository from $wiki_url..."
if ! git clone "$wiki_url" "$temp_dir"; then
    echo "Error: Failed to clone wiki repository. Please check your username and repository name."
    echo "Also ensure that the wiki is enabled for your repository."
    echo "To enable the wiki, go to your repository settings and check the 'Wiki' option."
    exit 1
fi

# Copy documentation files
echo "Copying documentation files to wiki repository..."
current_dir=$(pwd)
cp -r "$current_dir"/* "$temp_dir"/

# Remove this script from the copied files
rm -f "$temp_dir/import-to-github-wiki.sh"

# Commit and push changes
echo "Committing and pushing changes to GitHub wiki..."
cd "$temp_dir"
git add .
git commit -m "Import Redis Mirror Community Edition documentation"

echo ""
echo "Ready to push changes to GitHub wiki."
echo "You may be prompted for your GitHub credentials."
echo ""
read -p "Continue with push? (y/n): " push_confirm

if [[ $push_confirm != "y" && $push_confirm != "Y" ]]; then
    echo "Push cancelled. The changes have been committed but not pushed."
    echo "You can manually push the changes from: $temp_dir"
    exit 1
fi

if git push origin master; then
    echo "Successfully pushed changes to GitHub wiki!"
    echo "You can view your wiki at: https://github.com/$github_username/$repo_name/wiki"
else
    echo "Error: Failed to push changes to GitHub wiki."
    echo "You can manually push the changes from: $temp_dir"
    exit 1
fi

# Cleanup
read -p "Delete temporary directory? (y/n): " cleanup_confirm
if [[ $cleanup_confirm == "y" || $cleanup_confirm == "Y" ]]; then
    rm -rf "$temp_dir"
    echo "Temporary directory deleted."
else
    echo "Temporary directory not deleted: $temp_dir"
fi

echo ""
echo "====================================================="
echo "Import completed successfully!"
echo "You can view your Redis Mirror Community Edition documentation at:"
echo "https://github.com/$github_username/$repo_name/wiki"
echo "====================================================="