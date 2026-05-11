#!/usr/bin/env bash

# Binamik Pay API Development Environment
# Creates a tmux session with all necessary services

session_name="binamik-pay"
project_root="/Users/fabio/projects/binamik/binamik-pay-api"
node_version="22" # Versão do Node requerida pelo projeto

# Load nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

# Use correct node version
nvm use "$node_version" || {
  echo "❌ Erro: Node.js v${node_version} não está instalado"
  echo "Execute: nvm install ${node_version}"
  exit 1
}

# Load environment variables
cd "$project_root"
source .env

# Expose variables to TMUX session
tmux set-environment -t "$session_name" DATABASE_URL "$DATABASE_URL"
tmux set-environment -t "$session_name" DB_NAME "$DB_NAME"

# Initialize Postgres and Redis
echo "🚀 Inicializando Postgres e Redis..."
/opt/local/bin/podman-compose down 2>/dev/null || true
sleep 2
if ! /opt/local/bin/podman-compose up -d postgres redis; then
  echo "❌ Erro ao iniciar Postgres e Redis"
  exit 1
fi
sleep 10 # Aguarda containers ficarem ready
echo "✅ Postgres e Redis prontos"

# Create session (first window is created automatically at index 1)
tmux new-session -d -s "$session_name" -x 200 -y 50 -c "$project_root"

# Window 1: Editor (rename default window and open neovim)
tmux rename-window -t "$session_name:1" "editor"
tmux send-keys -t "$session_name:editor" "nvm use $node_version && nvim ." Enter

# Window 2: Server & Workers (split panes horizontally)
tmux new-window -t "$session_name" -n "dev" -c "$project_root"

# Send server command first
tmux send-keys -t "$session_name:dev" "nvm use $node_version && yarn dev:server" Enter

# Split the window vertically (side by side)
tmux split-window -t "$session_name:dev" -h -c "$project_root"

# Send workers command to the new pane
sleep 1 # Give server a moment to start
tmux send-keys -t "$session_name:dev" "nvm use $node_version && yarn dev:workers" Enter

# Balance panes
tmux select-layout -t "$session_name:dev" even-horizontal

# Window 3: Dadbod (Neovim with database connection)
tmux new-window -t "$session_name" -n "dadbod" -c "$project_root"
tmux send-keys -t "$session_name:dadbod" \
  "nvm use $node_version && "'nvim . "+lua vim.defer_fn(function() vim.cmd(\"DBUI\") vim.cmd(\"Neotree close\") end, 1000)"' Enter
# tmux send-keys -t "$session_name:dadbod" \
# 'nvim . "+lua vim.schedule(function() vim.cmd(\"DBUI\") vim.cmd(\"Neotree close\") end)"' Enter

# tmux send-keys -t "$session_name:dadbod" \
# 'nvim . "+autocmd VimEnter * DBUI | Neotree close"' Enter
# tmux send-keys -t "$session_name:dadbod" \
# 'nvim . -c "DBUI" -c "Neotree toggle"' Enter
# tmux send-keys -t "$session_name:dadbod" "nvim . -c ':DBUI'" Enter

# Focus on editor window before attaching
tmux select-window -t "$session_name:editor"

# Attach to session
tmux attach-session -t "$session_name"
