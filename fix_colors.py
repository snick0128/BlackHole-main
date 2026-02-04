import os
import re

# More robust patterns to catch multiline and variations
patterns = [
    # Match Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black (with variations)
    (r'Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\?\s*Colors\.white\s*:\s*Colors\.black87?', 'Colors.white'),
    (r'Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\?\s*Colors\.white70\s*:\s*Colors\.black54', 'Colors.white70'),
    (r'Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\?\s*Colors\.white\s*:\s*Theme\.of\(context\)\.colorScheme\.secondary', 'Colors.white'),
    (r'Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\?\s*Colors\.white\s*:\s*Colors\.black', 'Colors.white'),
    (r'Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\?\s*Colors\.white7?0?\s*:\s*Colors\.black[0-9]*', 'Colors.white'),
]

# Specifically target the split lines seen in song_list.dart and artists.dart
multiline_patterns = [
    (r'Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\n\s*\?\s*Colors\.white\s*\n\s*:\s*Colors\.black87?', 'Colors.white'),
    (r'Theme\.of\(context\)\.brightness\s*==\s*\n\s*Brightness\.dark\s*\n\s*\?\s*Colors\.white\s*\n\s*:\s*Colors\.black87?', 'Colors.white'),
    (r'color:\s*Theme\.of\(context\)\.brightness\s*==\s*Brightness\.dark\s*\?\s*Colors\.white\s*:\s*Colors\.black', 'color: Colors.white'),
]

def fix_file(filepath):
    with open(filepath, 'r') as f:
        content = f.read()
    
    original = content
    for pattern, replacement in patterns:
        content = re.sub(pattern, replacement, content)
    
    for pattern, replacement in multiline_patterns:
        content = re.sub(pattern, replacement, content, flags=re.MULTILINE)

    # Some hard-coded specific fixes for common patterns
    content = content.replace('Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black', 'Colors.white')
    content = content.replace('Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54', 'Colors.white70')
    
    if content != original:
        with open(filepath, 'w') as f:
            f.write(content)
        return True
    return False

def main():
    for root, dirs, files in os.walk('lib'):
        for file in files:
            if file.endswith('.dart'):
                filepath = os.path.join(root, file)
                if fix_file(filepath):
                    print(f"Fixed: {filepath}")

if __name__ == "__main__":
    main()
