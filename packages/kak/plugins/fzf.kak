define-command pick-buffers -docstring 'Select an open buffer using fzf' %{
  evaluate-commands %sh{
    BUFFER=$(printf "%s\n" "${kak_buflist}" | tr " " "\n" | grep -v "*" | ffzf --scheme=path --preview 'fzf-preview {}')
    if [ -n "$BUFFER" ]; then
      printf "buffer %s\n" "${BUFFER}"
    fi
  }
}

define-command pick-modified -docstring 'Select an changed file using fzf' %{
  evaluate-commands %sh{
    BUFFER=$(git status --untracked-files=all --short --porcelain | awk '!match($1, /D/){print $2}' | ffzf --scheme=path --preview 'fzf-preview {}')
    if [ -n "$BUFFER" ]; then
      printf "edit %s\n" "${BUFFER}"
    fi
  }
}

define-command pick-file -docstring 'Select an open buffer using fzf' %{
  evaluate-commands %sh{
    query="--prompt=>" # Workaround of needing a valid default-option
    if [ -n "$kak_buffile" ]; then
      directory=$(realpath -m --relative-base=$PWD $(dirname $kak_buffile))
      if [ "$directory" != "." ]; then
        query="--query=^$directory/ "
      fi
    fi

    buffer=$(fd --hidden --exclude .git --type f | ffzf "$query" --scheme=path --preview 'fzf-preview  {}')

    if [ -n "$buffer" ]; then
      printf "edit %s\n" "${buffer}"
    fi
  }
}

define-command -override -hidden lsp-show-goto-buffer -params 4 %{
   evaluate-commands %sh{
        export LSP_ROOT=$(realpath -m -- "$3")
        export FILE=$(realpath -m -- "$kak_buffile")
        case "$FILE" in
          "$LSP_ROOT"/*) display_file=${FILE#"$LSP_ROOT"/} ;;
          *) display_file=$FILE ;;
        esac
        if [ "$2" == "lsp-document-symbol" ]; then
          opts="--scheme=history --no-sort"
          output=$(echo "$4" | tail -n +2 | sed -r 's/└/┌/g')
        else
          opts="--scheme=path"
          output="$4"
        fi

        # ffzf starts its preview terminal in the current directory.
        cd "$LSP_ROOT" || exit 1
        # Keep the absolute target in hidden tab-separated fields.
        printf '%s\n' "$output" | while IFS= read -r entry; do
          [ -n "$entry" ] || continue
          case "$entry" in
            %:*) path=$FILE; display=$display_file; location=${entry#%:} ;;
            *:*) path=${entry%%:*}; location=${entry#*:}
                 case "$path" in
                   "$LSP_ROOT"/*) display=${path#"$LSP_ROOT"/} ;;
                   /*) display=$path ;;
                   *) display=$path; path=$LSP_ROOT/$path ;;
                 esac ;;
            *) printf '%s\t\t\t\n' "$entry"; continue ;;
          esac
          line=${location%%:*}
          case "$location" in
            *:*) column=${location#*:}; column=${column%%:*} ;;
            *) column= ;;
          esac
          if [ "$2" = "lsp-document-symbol" ]; then
            shown="$display:$location"
          else
            shown="$display:$line"
          fi
          printf '%s\t%s\t%s\t%s\n' "$shown" "$path" "$line" "$column"
        done | ffzf $opts --delimiter='\t' --with-nth=1 --nth=1 --preview='fzf-preview {2}:{3}' --preview-window="+{3}/2" --accept-nth 'edit "{2}" {3} {4}'
    }
}

# Needed to be overwritten, to avoid jumping to the start of the buffer
define-command -override -hidden lsp-show-document-symbol -params 4 -docstring "Render document symbols" %{
    lsp-show-goto-buffer *goto* lsp-document-symbol %arg{1} %arg{3}
}
