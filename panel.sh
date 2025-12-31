<?php
/*
 * IPTV PANEL - SINGLE FILE VERSION
 * Simpan sebagai: iptv_panel.php
 * Akses via: http://localhost/iptv_panel.php
 */

// ============================================
// BACKEND PHP CODE (Bagian atas file)
// ============================================

session_start();

// Database SQLite (No setup needed!)
define('DB_FILE', 'iptv_panel.db');

// Initialize database jika belum ada
function initDatabase() {
    if (!file_exists(DB_FILE)) {
        $db = new SQLite3(DB_FILE);
        
        // Create tables
        $db->exec("CREATE TABLE IF NOT EXISTS channels (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT,
            stream_url TEXT NOT NULL,
            logo_url TEXT,
            language TEXT DEFAULT 'id',
            status TEXT DEFAULT 'active',
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )");
        
        $db->exec("CREATE TABLE IF NOT EXISTS categories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color TEXT DEFAULT '#4361ee',
            status TEXT DEFAULT 'active'
        )");
        
        $db->exec("CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            password TEXT NOT NULL,
            email TEXT,
            role TEXT DEFAULT 'user',
            status TEXT DEFAULT 'active',
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )");
        
        $db->exec("CREATE TABLE IF NOT EXISTS activities (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER,
            activity TEXT,
            channel_name TEXT,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )");
        
        // Insert default categories
        $categories = [
            ['Berita', '#4361ee'],
            ['Hiburan', '#7209b7'],
            ['Olahraga', '#f72585'],
            ['Film', '#4cc9f0'],
            ['Anak-anak', '#ffbe0b']
        ];
        
        $stmt = $db->prepare("INSERT INTO categories (name, color) VALUES (?, ?)");
        foreach ($categories as $cat) {
            $stmt->bindValue(1, $cat[0], SQLITE3_TEXT);
            $stmt->bindValue(2, $cat[1], SQLITE3_TEXT);
            $stmt->execute();
        }
        
        // Insert default admin user (password: admin123)
        $hashedPassword = password_hash('admin123', PASSWORD_DEFAULT);
        $db->exec("INSERT INTO users (username, password, email, role) 
                   VALUES ('admin', '$hashedPassword', 'admin@iptv.com', 'admin')");
        
        // Insert sample channels
        $sampleChannels = [
            ['TV One', 'Berita', 'https://example.com/tvone.m3u8', 'https://via.placeholder.com/100x50/0066CC/FFFFFF?text=TVONE'],
            ['RCTI', 'Hiburan', 'https://example.com/rcti.m3u8', 'https://via.placeholder.com/100x50/FF0000/FFFFFF?text=RCTI'],
            ['SCTV', 'Hiburan', 'https://example.com/sctv.m3u8', 'https://via.placeholder.com/100x50/008000/FFFFFF?text=SCTV'],
            ['MNCTV', 'Hiburan', 'https://example.com/mnctv.m3u8', 'https://via.placeholder.com/100x50/FF6600/FFFFFF?text=MNCTV'],
            ['Metro TV', 'Berita', 'https://example.com/metrotv.m3u8', 'https://via.placeholder.com/100x50/800080/FFFFFF?text=METRO'],
            ['Trans TV', 'Hiburan', 'https://example.com/transtv.m3u8', 'https://via.placeholder.com/100x50/008080/FFFFFF?text=TRANS']
        ];
        
        $stmt = $db->prepare("INSERT INTO channels (name, category, stream_url, logo_url) VALUES (?, ?, ?, ?)");
        foreach ($sampleChannels as $channel) {
            $stmt->bindValue(1, $channel[0], SQLITE3_TEXT);
            $stmt->bindValue(2, $channel[1], SQLITE3_TEXT);
            $stmt->bindValue(3, $channel[2], SQLITE3_TEXT);
            $stmt->bindValue(4, $channel[3], SQLITE3_TEXT);
            $stmt->execute();
        }
        
        $db->close();
    }
}

// Initialize database
initDatabase();

// API Endpoints Handling
if (isset($_GET['action'])) {
    header('Content-Type: application/json');
    
    $db = new SQLite3(DB_FILE);
    $response = [];
    
    switch ($_GET['action']) {
        case 'login':
            $data = json_decode(file_get_contents('php://input'), true);
            $username = $data['username'] ?? '';
            $password = $data['password'] ?? '';
            
            $stmt = $db->prepare("SELECT * FROM users WHERE username = ?");
            $stmt->bindValue(1, $username, SQLITE3_TEXT);
            $result = $stmt->execute()->fetchArray(SQLITE3_ASSOC);
            
            if ($result && password_verify($password, $result['password'])) {
                $_SESSION['user_id'] = $result['id'];
                $_SESSION['username'] = $result['username'];
                $_SESSION['role'] = $result['role'];
                $response = ['success' => true, 'user' => $result];
            } else {
                $response = ['success' => false, 'message' => 'Username atau password salah'];
            }
            break;
            
        case 'logout':
            session_destroy();
            $response = ['success' => true];
            break;
            
        case 'get_channels':
            $result = $db->query("SELECT * FROM channels ORDER BY name");
            $channels = [];
            while ($row = $result->fetchArray(SQLITE3_ASSOC)) {
                $channels[] = $row;
            }
            $response = $channels;
            break;
            
        case 'add_channel':
            $data = json_decode(file_get_contents('php://input'), true);
            $stmt = $db->prepare("INSERT INTO channels (name, category, stream_url, logo_url, language, status) 
                                  VALUES (?, ?, ?, ?, ?, ?)");
            $stmt->bindValue(1, $data['name'], SQLITE3_TEXT);
            $stmt->bindValue(2, $data['category'], SQLITE3_TEXT);
            $stmt->bindValue(3, $data['stream_url'], SQLITE3_TEXT);
            $stmt->bindValue(4, $data['logo_url'], SQLITE3_TEXT);
            $stmt->bindValue(5, $data['language'] ?? 'id', SQLITE3_TEXT);
            $stmt->bindValue(6, $data['status'] ?? 'active', SQLITE3_TEXT);
            
            if ($stmt->execute()) {
                // Log activity
                $db->exec("INSERT INTO activities (user_id, activity, channel_name) 
                          VALUES ({$_SESSION['user_id']}, 'Menambah saluran', '{$data['name']}')");
                $response = ['success' => true, 'id' => $db->lastInsertRowID()];
            } else {
                $response = ['success' => false, 'error' => $db->lastErrorMsg()];
            }
            break;
            
        case 'delete_channel':
            $id = $_GET['id'] ?? 0;
            $stmt = $db->prepare("DELETE FROM channels WHERE id = ?");
            $stmt->bindValue(1, $id, SQLITE3_INTEGER);
            $response = ['success' => $stmt->execute()];
            break;
            
        case 'get_stats':
            $channels = $db->querySingle("SELECT COUNT(*) FROM channels");
            $categories = $db->querySingle("SELECT COUNT(*) FROM categories WHERE status = 'active'");
            $users = $db->querySingle("SELECT COUNT(*) FROM users WHERE status = 'active'");
            
            $response = [
                'channels' => $channels,
                'categories' => $categories,
                'users' => $users,
                'playlists' => 3 // Default value
            ];
            break;
            
        case 'get_activities':
            $result = $db->query("SELECT a.*, u.username FROM activities a 
                                 LEFT JOIN users u ON a.user_id = u.id 
                                 ORDER BY a.created_at DESC LIMIT 10");
            $activities = [];
            while ($row = $result->fetchArray(SQLITE3_ASSOC)) {
                $activities[] = $row;
            }
            $response = $activities;
            break;
            
        case 'get_categories':
            $result = $db->query("SELECT * FROM categories ORDER BY name");
            $categories = [];
            while ($row = $result->fetchArray(SQLITE3_ASSOC)) {
                $categories[] = $row;
            }
            $response = $categories;
            break;
    }
    
    $db->close();
    echo json_encode($response);
    exit;
}

// Check if user is logged in (except for login page)
$currentPage = basename($_SERVER['PHP_SELF']);
if (!isset($_SESSION['user_id']) && $currentPage === 'iptv_panel.php') {
    // Show login page
    ?>
    <!DOCTYPE html>
    <html lang="id">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Login - IPTV Panel</title>
        <style>
            * { margin: 0; padding: 0; box-sizing: border-box; }
            body { 
                font-family: 'Segoe UI', sans-serif;
                background: linear-gradient(135deg, #0f172a, #1e293b);
                height: 100vh;
                display: flex;
                align-items: center;
                justify-content: center;
            }
            .login-container {
                background: rgba(30, 41, 59, 0.95);
                padding: 40px;
                border-radius: 15px;
                box-shadow: 0 20px 40px rgba(0, 0, 0, 0.3);
                width: 100%;
                max-width: 400px;
            }
            .logo { 
                text-align: center;
                margin-bottom: 30px;
                color: #4cc9f0;
                font-size: 28px;
            }
            .logo i { margin-right: 10px; }
            .form-group { margin-bottom: 20px; }
            label { 
                display: block;
                margin-bottom: 8px;
                color: #cbd5e1;
                font-weight: 600;
            }
            input {
                width: 100%;
                padding: 12px 15px;
                background: #0f172a;
                border: 1px solid #334155;
                border-radius: 8px;
                color: #f8fafc;
                font-size: 16px;
            }
            input:focus {
                outline: none;
                border-color: #4cc9f0;
            }
            button {
                width: 100%;
                padding: 14px;
                background: #4361ee;
                color: white;
                border: none;
                border-radius: 8px;
                font-size: 16px;
                font-weight: 600;
                cursor: pointer;
                transition: all 0.3s;
            }
            button:hover {
                background: #3a56d4;
                transform: translateY(-2px);
            }
            .error {
                background: #f72585;
                color: white;
                padding: 10px;
                border-radius: 5px;
                margin-bottom: 15px;
                text-align: center;
                display: none;
            }
            .demo-info {
                margin-top: 20px;
                padding: 15px;
                background: rgba(76, 201, 240, 0.1);
                border-radius: 8px;
                color: #94a3b8;
                font-size: 14px;
            }
        </style>
    </head>
    <body>
        <div class="login-container">
            <div class="logo">
                <i class="fas fa-satellite-dish"></i> IPTV Panel
            </div>
            <div class="error" id="errorMessage"></div>
            <form id="loginForm">
                <div class="form-group">
                    <label for="username">Username</label>
                    <input type="text" id="username" value="admin" required>
                </div>
                <div class="form-group">
                    <label for="password">Password</label>
                    <input type="password" id="password" value="admin123" required>
                </div>
                <button type="submit">Login</button>
            </form>
            <div class="demo-info">
                <strong>Demo Account:</strong><br>
                Username: admin<br>
                Password: admin123
            </div>
        </div>
        
        <script>
            document.getElementById('loginForm').addEventListener('submit', async function(e) {
                e.preventDefault();
                
                const username = document.getElementById('username').value;
                const password = document.getElementById('password').value;
                
                try {
                    const response = await fetch('?action=login', {
                        method: 'POST',
                        headers: {
                            'Content-Type': 'application/json'
                        },
                        body: JSON.stringify({ username, password })
                    });
                    
                    const result = await response.json();
                    
                    if (result.success) {
                        window.location.reload();
                    } else {
                        document.getElementById('errorMessage').textContent = result.message;
                        document.getElementById('errorMessage').style.display = 'block';
                    }
                } catch (error) {
                    document.getElementById('errorMessage').textContent = 'Koneksi error';
                    document.getElementById('errorMessage').style.display = 'block';
                }
            });
        </script>
    </body>
    </html>
    <?php
    exit;
}

// If logged in, show the main panel
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Panel IPTV Premium</title>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <style>
        :root {
            --primary: #4361ee;
            --primary-dark: #3a56d4;
            --secondary: #7209b7;
            --dark: #121826;
            --light: #f8f9fa;
            --gray: #6c757d;
            --success: #4cc9f0;
            --danger: #f72585;
            --warning: #ffbe0b;
            --border-radius: 10px;
            --box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
        }

        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
        }

        body {
            background-color: #0f172a;
            color: var(--light);
            min-height: 100vh;
        }

        .container {
            display: flex;
            min-height: 100vh;
        }

        /* Sidebar */
        .sidebar {
            width: 250px;
            background-color: var(--dark);
            padding: 20px 0;
            box-shadow: var(--box-shadow);
            z-index: 100;
        }

        .logo {
            padding: 0 20px 20px;
            border-bottom: 1px solid rgba(255, 255, 255, 0.1);
            margin-bottom: 20px;
        }

        .logo h2 {
            color: var(--primary);
            display: flex;
            align-items: center;
            gap: 10px;
        }

        .logo i {
            color: var(--success);
        }

        .user-info {
            padding: 0 20px 20px;
            color: var(--gray);
            font-size: 14px;
        }

        .nav-menu {
            list-style: none;
        }

        .nav-item {
            margin-bottom: 5px;
        }

        .nav-link {
            display: flex;
            align-items: center;
            gap: 12px;
            padding: 15px 20px;
            color: var(--light);
            text-decoration: none;
            transition: all 0.3s;
        }

        .nav-link:hover, .nav-link.active {
            background-color: rgba(67, 97, 238, 0.2);
            border-left: 4px solid var(--primary);
            color: var(--success);
        }

        .nav-link i {
            width: 20px;
            text-align: center;
        }

        /* Main Content */
        .main-content {
            flex: 1;
            padding: 20px;
            overflow-y: auto;
        }

        .header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 30px;
            padding-bottom: 15px;
            border-bottom: 1px solid rgba(255, 255, 255, 0.1);
        }

        .header h1 {
            font-size: 1.8rem;
            color: var(--light);
        }

        .header-actions {
            display: flex;
            gap: 10px;
        }

        .btn {
            padding: 10px 20px;
            border: none;
            border-radius: var(--border-radius);
            cursor: pointer;
            font-weight: 600;
            transition: all 0.3s;
            display: inline-flex;
            align-items: center;
            gap: 8px;
        }

        .btn-primary {
            background-color: var(--primary);
            color: white;
        }

        .btn-primary:hover {
            background-color: var(--primary-dark);
            transform: translateY(-2px);
        }

        .btn-success {
            background-color: var(--success);
            color: var(--dark);
        }

        .btn-danger {
            background-color: var(--danger);
            color: white;
        }

        .btn-warning {
            background-color: var(--warning);
            color: var(--dark);
        }

        /* Stats Cards */
        .stats-cards {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
            gap: 20px;
            margin-bottom: 30px;
        }

        .stat-card {
            background: linear-gradient(135deg, #1e293b, #334155);
            border-radius: var(--border-radius);
            padding: 20px;
            display: flex;
            align-items: center;
            gap: 20px;
            box-shadow: var(--box-shadow);
            transition: transform 0.3s;
        }

        .stat-card:hover {
            transform: translateY(-5px);
        }

        .stat-icon {
            width: 60px;
            height: 60px;
            border-radius: 50%;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 24px;
        }

        .stat-icon.channels {
            background-color: rgba(67, 97, 238, 0.2);
            color: var(--primary);
        }

        .stat-icon.categories {
            background-color: rgba(114, 9, 183, 0.2);
            color: var(--secondary);
        }

        .stat-icon.playlists {
            background-color: rgba(76, 201, 240, 0.2);
            color: var(--success);
        }

        .stat-icon.users {
            background-color: rgba(247, 37, 133, 0.2);
            color: var(--danger);
        }

        .stat-info h3 {
            font-size: 2rem;
            margin-bottom: 5px;
        }

        .stat-info p {
            color: var(--gray);
        }

        /* Content Sections */
        .content-section {
            background-color: #1e293b;
            border-radius: var(--border-radius);
            padding: 25px;
            margin-bottom: 30px;
            box-shadow: var(--box-shadow);
            display: none;
        }

        .active-section {
            display: block;
        }

        .section-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 20px;
        }

        .section-title {
            font-size: 1.4rem;
            color: var(--light);
        }

        .table-container {
            overflow-x: auto;
        }

        table {
            width: 100%;
            border-collapse: collapse;
        }

        thead {
            background-color: #0f172a;
        }

        th {
            padding: 15px;
            text-align: left;
            font-weight: 600;
            color: var(--success);
            border-bottom: 2px solid #334155;
        }

        td {
            padding: 15px;
            border-bottom: 1px solid #334155;
        }

        tr:hover {
            background-color: rgba(67, 97, 238, 0.05);
        }

        .status {
            padding: 5px 10px;
            border-radius: 20px;
            font-size: 0.8rem;
            font-weight: 600;
        }

        .status.active {
            background-color: rgba(76, 201, 240, 0.2);
            color: var(--success);
        }

        .status.inactive {
            background-color: rgba(247, 37, 133, 0.2);
            color: var(--danger);
        }

        .actions {
            display: flex;
            gap: 8px;
        }

        .action-btn {
            width: 36px;
            height: 36px;
            border-radius: 50%;
            display: flex;
            align-items: center;
            justify-content: center;
            cursor: pointer;
            transition: all 0.3s;
            border: none;
            color: white;
        }

        .action-btn.edit {
            background-color: rgba(76, 201, 240, 0.2);
            color: var(--success);
        }

        .action-btn.delete {
            background-color: rgba(247, 37, 133, 0.2);
            color: var(--danger);
        }

        .action-btn.play {
            background-color: rgba(67, 97, 238, 0.2);
            color: var(--primary);
        }

        .action-btn:hover {
            transform: scale(1.1);
        }

        /* Video Player */
        .video-container {
            display: none;
            position: fixed;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            background-color: rgba(0, 0, 0, 0.9);
            z-index: 1000;
            flex-direction: column;
            justify-content: center;
            align-items: center;
        }

        .video-player {
            width: 90%;
            max-width: 1200px;
            background-color: #1e293b;
            border-radius: var(--border-radius);
            overflow: hidden;
        }

        .video-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding: 15px 20px;
            background-color: #0f172a;
        }

        .video-title {
            font-size: 1.2rem;
            color: var(--light);
        }

        .close-player {
            background: none;
            border: none;
            color: var(--danger);
            font-size: 24px;
            cursor: pointer;
        }

        video {
            width: 100%;
            height: auto;
            max-height: 70vh;
            display: block;
        }

        /* Form Styles */
        .form-group {
            margin-bottom: 20px;
        }

        .form-group label {
            display: block;
            margin-bottom: 8px;
            color: var(--light);
            font-weight: 600;
        }

        .form-control {
            width: 100%;
            padding: 12px 15px;
            background-color: #0f172a;
            border: 1px solid #334155;
            border-radius: var(--border-radius);
            color: var(--light);
            font-size: 1rem;
        }

        .form-control:focus {
            outline: none;
            border-color: var(--primary);
        }

        .form-row {
            display: flex;
            gap: 20px;
        }

        .form-row .form-group {
            flex: 1;
        }

        /* Modal */
        .modal {
            display: none;
            position: fixed;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            background-color: rgba(0, 0, 0, 0.8);
            z-index: 1001;
            justify-content: center;
            align-items: center;
        }

        .modal-content {
            background-color: #1e293b;
            width: 90%;
            max-width: 600px;
            border-radius: var(--border-radius);
            padding: 30px;
            box-shadow: 0 10px 30px rgba(0, 0, 0, 0.3);
        }

        .modal-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 20px;
        }

        .modal-title {
            font-size: 1.5rem;
            color: var(--light);
        }

        .close-modal {
            background: none;
            border: none;
            color: var(--gray);
            font-size: 24px;
            cursor: pointer;
        }

        .close-modal:hover {
            color: var(--danger);
        }

        /* Alert */
        .alert {
            padding: 15px;
            border-radius: var(--border-radius);
            margin-bottom: 20px;
            display: none;
        }

        .alert-success {
            background-color: rgba(76, 201, 240, 0.2);
            color: var(--success);
            border: 1px solid var(--success);
        }

        .alert-error {
            background-color: rgba(247, 37, 133, 0.2);
            color: var(--danger);
            border: 1px solid var(--danger);
        }

        /* Responsive */
        @media (max-width: 992px) {
            .container {
                flex-direction: column;
            }
            
            .sidebar {
                width: 100%;
                padding: 10px 0;
            }
            
            .nav-menu {
                display: flex;
                overflow-x: auto;
            }
            
            .nav-item {
                margin-bottom: 0;
                flex-shrink: 0;
            }
            
            .nav-link {
                padding: 10px 15px;
                border-left: none;
                border-bottom: 3px solid transparent;
            }
            
            .nav-link:hover, .nav-link.active {
                border-left: none;
                border-bottom: 3px solid var(--primary);
            }
        }

        @media (max-width: 768px) {
            .stats-cards {
                grid-template-columns: repeat(2, 1fr);
            }
            
            .form-row {
                flex-direction: column;
                gap: 0;
            }
        }

        @media (max-width: 576px) {
            .stats-cards {
                grid-template-columns: 1fr;
            }
            
            .header {
                flex-direction: column;
                align-items: flex-start;
                gap: 15px;
            }
            
            .header-actions {
                width: 100%;
                justify-content: space-between;
            }
        }
    </style>
</head>
<body>
    <div class="container">
        <!-- Sidebar -->
        <aside class="sidebar">
            <div class="logo">
                <h2><i class="fas fa-satellite-dish"></i> IPTV Panel</h2>
            </div>
            <div class="user-info">
                <p><i class="fas fa-user"></i> <?php echo htmlspecialchars($_SESSION['username']); ?></p>
                <p><i class="fas fa-shield-alt"></i> <?php echo htmlspecialchars($_SESSION['role']); ?></p>
            </div>
            <ul class="nav-menu">
                <li class="nav-item">
                    <a href="#dashboard" class="nav-link active" data-section="dashboard">
                        <i class="fas fa-tv"></i>
                        <span>Dashboard</span>
                    </a>
                </li>
                <li class="nav-item">
                    <a href="#channels" class="nav-link" data-section="channels">
                        <i class="fas fa-broadcast-tower"></i>
                        <span>Saluran TV</span>
                    </a>
                </li>
                <li class="nav-item">
                    <a href="#playlists" class="nav-link" data-section="playlists">
                        <i class="fas fa-list"></i>
                        <span>Playlist</span>
                    </a>
                </li>
                <li class="nav-item">
                    <a href="#categories" class="nav-link" data-section="categories">
                        <i class="fas fa-folder"></i>
                        <span>Kategori</span>
                    </a>
                </li>
                <li class="nav-item">
                    <a href="#settings" class="nav-link" data-section="settings">
                        <i class="fas fa-cog"></i>
                        <span>Pengaturan</span>
                    </a>
                </li>
                <li class="nav-item">
                    <a href="#" class="nav-link" id="logoutBtn">
                        <i class="fas fa-sign-out-alt"></i>
                        <span>Logout</span>
                    </a>
                </li>
            </ul>
        </aside>

        <!-- Main Content -->
        <main class="main-content">
            <!-- Header -->
            <header class="header">
                <h1>Dashboard IPTV</h1>
                <div class="header-actions">
                    <button class="btn btn-primary" id="addChannelBtn">
                        <i class="fas fa-plus"></i> Tambah Saluran
                    </button>
                    <button class="btn btn-success" id="importPlaylistBtn">
                        <i class="fas fa-file-import"></i> Impor M3U
                    </button>
                </div>
            </header>

            <!-- Alert -->
            <div class="alert" id="alertMessage"></div>

            <!-- Dashboard Section -->
            <section id="dashboard" class="content-section active-section">
                <div class="section-header">
                    <h2 class="section-title">Ringkasan Statistik</h2>
                </div>
                <div class="stats-cards">
                    <div class="stat-card">
                        <div class="stat-icon channels">
                            <i class="fas fa-tv"></i>
                        </div>
                        <div class="stat-info">
                            <h3 id="totalChannels">0</h3>
                            <p>Total Saluran</p>
                        </div>
                    </div>
                    <div class="stat-card">
                        <div class="stat-icon categories">
                            <i class="fas fa-folder"></i>
                        </div>
                        <div class="stat-info">
                            <h3 id="totalCategories">0</h3>
                            <p>Kategori</p>
                        </div>
                    </div>
                    <div class="stat-card">
                        <div class="stat-icon playlists">
                            <i class="fas fa-list"></i>
                        </div>
                        <div class="stat-info">
                            <h3 id="totalPlaylists">0</h3>
                            <p>Playlist</p>
                        </div>
                    </div>
                    <div class="stat-card">
                        <div class="stat-icon users">
                            <i class="fas fa-users"></i>
                        </div>
                        <div class="stat-info">
                            <h3 id="totalUsers">0</h3>
                            <p>Pengguna</p>
                        </div>
                    </div>
                </div>
                
                <!-- Recent Activity -->
                <div class="section-header" style="margin-top: 30px;">
                    <h2 class="section-title">Aktivitas Terbaru</h2>
                </div>
                <div class="table-container">
                    <table>
                        <thead>
                            <tr>
                                <th>Waktu</th>
                                <th>Pengguna</th>
                                <th>Aktivitas</th>
                                <th>Saluran</th>
                            </tr>
                        </thead>
                        <tbody id="activityTable">
                            <!-- Activity data will be loaded here -->
                        </tbody>
                    </table>
                </div>
            </section>

            <!-- Channels Section -->
            <section id="channels" class="content-section">
                <div class="section-header">
                    <h2 class="section-title">Manajemen Saluran TV</h2>
                    <div>
                        <button class="btn btn-primary" id="addChannelBtn2">
                            <i class="fas fa-plus"></i> Tambah Saluran
                        </button>
                    </div>
                </div>
                <div class="table-container">
                    <table>
                        <thead>
                            <tr>
                                <th>Nama</th>
                                <th>Kategori</th>
                                <th>URL Stream</th>
                                <th>Status</th>
                                <th>Aksi</th>
                            </tr>
                        </thead>
                        <tbody id="channelsTable">
                            <!-- Channels data will be loaded here -->
                        </tbody>
                    </table>
                </div>
            </section>

            <!-- Playlists Section -->
            <section id="playlists" class="content-section">
                <div class="section-header">
                    <h2 class="section-title">Manajemen Playlist</h2>
                    <div>
                        <button class="btn btn-primary" id="addPlaylistBtn">
                            <i class="fas fa-plus"></i> Buat Playlist
                        </button>
                        <button class="btn btn-success" id="exportM3UBtn">
                            <i class="fas fa-file-export"></i> Export M3U
                        </button>
                    </div>
                </div>
                <div class="form-group">
                    <textarea id="m3uContent" class="form-control" rows="10" placeholder="Tempel konten M3U di sini..."></textarea>
                </div>
                <button class="btn btn-primary" id="parseM3UBtn">
                    <i class="fas fa-paragraph"></i> Parse M3U
                </button>
            </section>

            <!-- Categories Section -->
            <section id="categories" class="content-section">
                <div class="section-header">
                    <h2 class="section-title">Manajemen Kategori</h2>
                    <div>
                        <button class="btn btn-primary" id="addCategoryBtn">
                            <i class="fas fa-plus"></i> Tambah Kategori
                        </button>
                    </div>
                </div>
                <div class="table-container">
                    <table>
                        <thead>
                            <tr>
                                <th>Nama</th>
                                <th>Jumlah Saluran</th>
                                <th>Warna</th>
                                <th>Status</th>
                                <th>Aksi</th>
                            </tr>
                        </thead>
                        <tbody id="categoriesTable">
                            <!-- Categories data will be loaded here -->
                        </tbody>
                    </table>
                </div>
            </section>

            <!-- Settings Section -->
            <section id="settings" class="content-section">
                <div class="section-header">
                    <h2 class="section-title">Pengaturan Sistem</h2>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label for="playerType">Tipe Pemutar Default</label>
                        <select id="playerType" class="form-control">
                            <option value="html5">HTML5 Player</option>
                            <option value="hls">HLS.js Player</option>
                            <option value="dash">Dash.js Player</option>
                        </select>
                    </div>
                    <div class="form-group">
                        <label for="backupInterval">Auto Backup</label>
                        <select id="backupInterval" class="form-control">
                            <option value="daily">Setiap Hari</option>
                            <option value="weekly">Setiap Minggu</option>
                            <option value="monthly">Setiap Bulan</option>
                        </select>
                    </div>
                </div>
                <div class="form-group">
                    <label for="apiKey">API Key</label>
                    <input type="text" id="apiKey" class="form-control" readonly value="<?php echo bin2hex(random_bytes(16)); ?>">
                </div>
                <div class="form-group">
                    <label>
                        <input type="checkbox" id="autoUpdate" checked> Pembaruan Otomatis
                    </label>
                </div>
                <div class="form-group">
                    <label>
                        <input type="checkbox" id="enableLogging" checked> Aktifkan Logging
                    </label>
                </div>
                <button class="btn btn-success" id="saveSettings">
                    <i class="fas fa-save"></i> Simpan Pengaturan
                </button>
                
                <!-- Database Info -->
                <div class="section-header" style="margin-top: 40px;">
                    <h2 class="section-title">Informasi Database</h2>
                </div>
                <div class="form-group">
                    <p>File Database: <code>iptv_panel.db</code></p>
                    <p>Ukuran: <span id="dbSize">0 KB</span></p>
                    <button class="btn btn-warning" id="backupDbBtn">
                        <i class="fas fa-database"></i> Backup Database
                    </button>
                    <button class="btn btn-danger" id="resetDbBtn">
                        <i class="fas fa-redo"></i> Reset Database
                    </button>
                </div>
            </section>
        </main>
    </div>

    <!-- Video Player -->
    <div class="video-container" id="videoPlayer">
        <div class="video-player">
            <div class="video-header">
                <div class="video-title" id="videoTitle">Nama Saluran</div>
                <button class="close-player" id="closePlayer">&times;</button>
            </div>
            <video id="player" controls>
                <source src="" type="application/x-mpegURL">
                Browser Anda tidak mendukung pemutar video.
            </video>
        </div>
    </div>

    <!-- Add Channel Modal -->
    <div class="modal" id="addChannelModal">
        <div class="modal-content">
            <div class="modal-header">
                <h3 class="modal-title">Tambah Saluran Baru</h3>
                <button class="close-modal" id="closeChannelModal">&times;</button>
            </div>
            <form id="channelForm">
                <div class="form-group">
                    <label for="channelName">Nama Saluran</label>
                    <input type="text" id="channelName" class="form-control" placeholder="Contoh: TV One" required>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label for="channelCategory">Kategori</label>
                        <select id="channelCategory" class="form-control" required>
                            <!-- Categories will be loaded here -->
                        </select>
                    </div>
                    <div class="form-group">
                        <label for="channelLanguage">Bahasa</label>
                        <select id="channelLanguage" class="form-control" required>
                            <option value="id">Indonesia</option>
                            <option value="en">Inggris</option>
                            <option value="other">Lainnya</option>
                        </select>
                    </div>
                </div>
                <div class="form-group">
                    <label for="streamUrl">URL Stream</label>
                    <input type="url" id="streamUrl" class="form-control" placeholder="https://example.com/stream.m3u8" required>
                </div>
                <div class="form-group">
                    <label for="channelLogo">URL Logo</label>
                    <input type="url" id="channelLogo" class="form-control" placeholder="https://example.com/logo.png">
                </div>
                <div class="form-group">
                    <label for="channelStatus">Status</label>
                    <select id="channelStatus" class="form-control" required>
                        <option value="active">Aktif</option>
                        <option value="inactive">Tidak Aktif</option>
                    </select>
                </div>
                <button type="submit" class="btn btn-primary" style="width: 100%;">
                    <i class="fas fa-save"></i> Simpan Saluran
                </button>
            </form>
        </div>
    </div>

    <script>
        // Global variables
        let currentChannels = [];
        
        // DOM elements
        const navLinks = document.querySelectorAll('.nav-link');
        const sections = document.querySelectorAll('.content-section');
        const addChannelBtns = document.querySelectorAll('#addChannelBtn, #addChannelBtn2');
        const addChannelModal = document.getElementById('addChannelModal');
        const closeChannelModal = document.getElementById('closeChannelModal');
        const channelForm = document.getElementById('channelForm');
        const videoPlayer = document.getElementById('videoPlayer');
        const closePlayer = document.getElementById('closePlayer');
        const player = document.getElementById('player');
        const videoTitle = document.getElementById('videoTitle');
        const alertMessage = document.getElementById('alertMessage');

        // Initialize the panel
        document.addEventListener('DOMContentLoaded', function() {
            loadDashboardData();
            loadChannels();
            loadCategories();
            loadActivities();
            updateDbInfo();
            
            // Navigation
            navLinks.forEach(link => {
                link.addEventListener('click', function(e) {
                    if (this.id === 'logoutBtn') {
                        e.preventDefault();
                        logout();
                        return;
                    }
                    
                    e.preventDefault();
                    const sectionId = this.getAttribute('data-section');
                    
                    // Update active nav link
                    navLinks.forEach(nav => nav.classList.remove('active'));
                    this.classList.add('active');
                    
                    // Show selected section
                    sections.forEach(section => {
                        section.classList.remove('active-section');
                        if (section.id === sectionId) {
                            section.classList.add('active-section');
                            
                            // Refresh data based on section
                            if (sectionId === 'channels') {
                                loadChannels();
                            } else if (sectionId === 'dashboard') {
                                loadDashboardData();
                                loadActivities();
                            } else if (sectionId === 'categories') {
                                loadCategories();
                            }
                        }
                    });
                });
            });
            
            // Add channel buttons
            addChannelBtns.forEach(btn => {
                btn.addEventListener('click', function() {
                    showAddChannelModal();
                });
            });
            
            // Close channel modal
            closeChannelModal.addEventListener('click', function() {
                addChannelModal.style.display = 'none';
            });
            
            // Close video player
            closePlayer.addEventListener('click', function() {
                videoPlayer.style.display = 'none';
                player.pause();
            });
            
            // Handle channel form submission
            channelForm.addEventListener('submit', async function(e) {
                e.preventDefault();
                
                const channelData = {
                    name: document.getElementById('channelName').value,
                    category: document.getElementById('channelCategory').value,
                    stream_url: document.getElementById('streamUrl').value,
                    logo_url: document.getElementById('channelLogo').value || '',
                    language: document.getElementById('channelLanguage').value,
                    status: document.getElementById('channelStatus').value
                };
                
                try {
                    const response = await fetch('?action=add_channel', {
                        method: 'POST',
                        headers: {
                            'Content-Type': 'application/json'
                        },
                        body: JSON.stringify(channelData)
                    });
                    
                    const result = await response.json();
                    
                    if (result.success) {
                        showAlert('Saluran berhasil ditambahkan!', 'success');
                        addChannelModal.style.display = 'none';
                        channelForm.reset();
                        loadChannels();
                        loadDashboardData();
                        loadActivities();
                    } else {
                        showAlert('Gagal menambahkan saluran: ' + result.error, 'error');
                    }
                } catch (error) {
                    showAlert('Error koneksi: ' + error.message, 'error');
                }
            });
            
            // Save settings
            document.getElementById('saveSettings').addEventListener('click', function() {
                showAlert('Pengaturan berhasil disimpan!', 'success');
                localStorage.setItem('iptv_settings', JSON.stringify({
                    playerType: document.getElementById('playerType').value,
                    backupInterval: document.getElementById('backupInterval').value,
                    autoUpdate: document.getElementById('autoUpdate').checked,
                    enableLogging: document.getElementById('enableLogging').checked
                }));
            });
            
            // Import M3U button
            document.getElementById('importPlaylistBtn').addEventListener('click', function() {
                document.querySelector('[data-section="playlists"]').click();
            });
            
            // Parse M3U button
            document.getElementById('parseM3UBtn').addEventListener('click', parseM3UContent);
            
            // Export M3U button
            document.getElementById('exportM3UBtn').addEventListener('click', exportToM3U);
            
            // Backup database
            document.getElementById('backupDbBtn').addEventListener('click', backupDatabase);
            
            // Reset database
            document.getElementById('resetDbBtn').addEventListener('click', function() {
                if (confirm('Yakin ingin mereset database? Semua data akan dihapus dan dikembalikan ke default.')) {
                    resetDatabase();
                }
            });
            
            // Load saved settings
            const savedSettings = localStorage.getItem('iptv_settings');
            if (savedSettings) {
                const settings = JSON.parse(savedSettings);
                document.getElementById('playerType').value = settings.playerType || 'html5';
                document.getElementById('backupInterval').value = settings.backupInterval || 'daily';
                document.getElementById('autoUpdate').checked = settings.autoUpdate !== false;
                document.getElementById('enableLogging').checked = settings.enableLogging !== false;
            }
        });

        // Show alert message
        function showAlert(message, type = 'success') {
            alertMessage.textContent = message;
            alertMessage.className = `alert alert-${type}`;
            alertMessage.style.display = 'block';
            
            setTimeout(() => {
                alertMessage.style.display = 'none';
            }, 5000);
        }

        // Load dashboard data
        async function loadDashboardData() {
            try {
                const response = await fetch('?action=get_stats');
                const stats = await response.json();
                
                document.getElementById('totalChannels').textContent = stats.channels;
                document.getElementById('totalCategories').textContent = stats.categories;
                document.getElementById('totalPlaylists').textContent = stats.playlists;
                document.getElementById('totalUsers').textContent = stats.users;
            } catch (error) {
                console.error('Error loading dashboard:', error);
            }
        }

        // Load channels
        async function loadChannels() {
            try {
                const response = await fetch('?action=get_channels');
                currentChannels = await response.json();
                
                const tableBody = document.getElementById('channelsTable');
                tableBody.innerHTML = '';
                
                currentChannels.forEach(channel => {
                    const row = document.createElement('tr');
                    row.innerHTML = `
                        <td>${escapeHtml(channel.name)}</td>
                        <td>${escapeHtml(channel.category)}</td>
                        <td><small>${escapeHtml(channel.stream_url.substring(0, 40))}...</small></td>
                        <td><span class="status ${channel.status}">${channel.status === 'active' ? 'Aktif' : 'Tidak Aktif'}</span></td>
                        <td>
                            <div class="actions">
                                <button class="action-btn play" onclick="playChannel('${escapeHtml(channel.name)}', '${escapeHtml(channel.stream_url)}')">
                                    <i class="fas fa-play"></i>
                                </button>
                                <button class="action-btn delete" onclick="deleteChannel(${channel.id}, '${escapeHtml(channel.name)}')">
                                    <i class="fas fa-trash"></i>
                                </button>
                            </div>
                        </td>
                    `;
                    tableBody.appendChild(row);
                });
            } catch (error) {
                console.error('Error loading channels:', error);
            }
        }

        // Load categories
        async function loadCategories() {
            try {
                const response = await fetch('?action=get_categories');
                const categories = await response.json();
                
                // Update category dropdown
                const categorySelect = document.getElementById('channelCategory');
                categorySelect.innerHTML = '<option value="">Pilih Kategori</option>';
                categories.forEach(cat => {
                    if (cat.status === 'active') {
                        const option = document.createElement('option');
                        option.value = cat.name;
                        option.textContent = cat.name;
                        categorySelect.appendChild(option);
                    }
                });
                
                // Update categories table
                const tableBody = document.getElementById('categoriesTable');
                tableBody.innerHTML = '';
                
                categories.forEach(cat => {
                    const row = document.createElement('tr');
                    row.innerHTML = `
                        <td>${escapeHtml(cat.name)}</td>
                        <td>0</td>
                        <td><span style="display: inline-block; width: 20px; height: 20px; background-color: ${cat.color}; border-radius: 3px;"></span></td>
                        <td><span class="status ${cat.status}">${cat.status === 'active' ? 'Aktif' : 'Tidak Aktif'}</span></td>
                        <td>
                            <div class="actions">
                                <button class="action-btn delete" onclick="deleteCategory(${cat.id}, '${escapeHtml(cat.name)}')">
                                    <i class="fas fa-trash"></i>
                                </button>
                            </div>
                        </td>
                    `;
                    tableBody.appendChild(row);
                });
            } catch (error) {
                console.error('Error loading categories:', error);
            }
        }

        // Load activities
        async function loadActivities() {
            try {
                const response = await fetch('?action=get_activities');
                const activities = await response.json();
                
                const tableBody = document.getElementById('activityTable');
                tableBody.innerHTML = '';
                
                activities.forEach(activity => {
                    const time = new Date(activity.created_at).toLocaleTimeString('id-ID', {
                        hour: '2-digit',
                        minute: '2-digit'
                    });
                    
                    const row = document.createElement('tr');
                    row.innerHTML = `
                        <td>${time}</td>
                        <td>${escapeHtml(activity.username || 'System')}</td>
                        <td>${escapeHtml(activity.activity)}</td>
                        <td>${escapeHtml(activity.channel_name || '-')}</td>
                    `;
                    tableBody.appendChild(row);
                });
            } catch (error) {
                console.error('Error loading activities:', error);
            }
        }

        // Show add channel modal
        function showAddChannelModal() {
            addChannelModal.style.display = 'flex';
            document.getElementById('channelName').focus();
        }

        // Play channel
        function playChannel(name, url) {
            videoTitle.textContent = name;
            videoPlayer.style.display = 'flex';
            
            // For demo, use a test stream. In production, use the actual URL
            const testStream = "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8";
            player.src = url.includes('example.com') ? testStream : url;
            player.load();
            player.play().catch(e => {
                console.error('Playback failed:', e);
                showAlert('Tidak dapat memutar stream. Coba URL lain.', 'error');
            });
        }

        // Delete channel
        async function deleteChannel(id, name) {
            if (!confirm(`Yakin ingin menghapus saluran "${name}"?`)) return;
            
            try {
                const response = await fetch(`?action=delete_channel&id=${id}`);
                const result = await response.json();
                
                if (result.success) {
                    showAlert(`Saluran "${name}" berhasil dihapus`, 'success');
                    loadChannels();
                    loadDashboardData();
                    loadActivities();
                } else {
                    showAlert('Gagal menghapus saluran', 'error');
                }
            } catch (error) {
                showAlert('Error: ' + error.message, 'error');
            }
        }

        // Delete category
        async function deleteCategory(id, name) {
            if (!confirm(`Yakin ingin menghapus kategori "${name}"?`)) return;
            
            // In real app, you would call API to delete category
            showAlert(`Kategori "${name}" berhasil dihapus (demo)`, 'success');
        }

        // Parse M3U content
        function parseM3UContent() {
            const m3uContent = document.getElementById('m3uContent').value;
            if (!m3uContent.trim()) {
                showAlert('Masukkan konten M3U terlebih dahulu', 'error');
                return;
            }
            
            const lines = m3uContent.split('\n');
            const channels = [];
            let currentChannel = {};
            
            for (let i = 0; i < lines.length; i++) {
                const line = lines[i].trim();
                
                if (line.startsWith('#EXTINF:')) {
                    const match = line.match(/#EXTINF:(-?\d+)\s*(.*)/);
                    if (match) {
                        const info = match[2];
                        const nameMatch = info.match(/,(.*)/);
                        const tvgNameMatch = info.match(/tvg-name="([^"]*)"/);
                        const tvgLogoMatch = info.match(/tvg-logo="([^"]*)"/);
                        const groupMatch = info.match(/group-title="([^"]*)"/);
                        
                        currentChannel = {
                            name: nameMatch ? nameMatch[1].trim() : 'Unknown',
                            logo_url: tvgLogoMatch ? tvgLogoMatch[1] : '',
                            category: groupMatch ? groupMatch[1] : 'Umum'
                        };
                    }
                } else if (line.startsWith('http')) {
                    currentChannel.stream_url = line;
                    channels.push({...currentChannel});
                    currentChannel = {};
                }
            }
            
            // Add parsed channels to table
            const tableBody = document.getElementById('channelsTable');
            const fragment = document.createDocumentFragment();
            
            channels.forEach((channel, index) => {
                const row = document.createElement('tr');
                row.innerHTML = `
                    <td>${escapeHtml(channel.name)}</td>
                    <td>${escapeHtml(channel.category)}</td>
                    <td><small>${escapeHtml(channel.stream_url.substring(0, 40))}...</small></td>
                    <td><span class="status active">Aktif</span></td>
                    <td>
                        <div class="actions">
                            <button class="action-btn play" onclick="playChannel('${escapeHtml(channel.name)}', '${escapeHtml(channel.stream_url)}')">
                                <i class="fas fa-play"></i>
                            </button>
                            <button class="action-btn delete" onclick="showAlert('Untuk menyimpan permanen, gunakan form tambah saluran', 'info')">
                                <i class="fas fa-save"></i>
                            </button>
                        </div>
                    </td>
                `;
                fragment.appendChild(row);
            });
            
            tableBody.innerHTML = '';
            tableBody.appendChild(fragment);
            
            showAlert(`Berhasil memparse ${channels.length} saluran dari M3U`, 'success');
        }

        // Export to M3U format
        function exportToM3U() {
            if (currentChannels.length === 0) {
                showAlert('Tidak ada saluran untuk diexport', 'error');
                return;
            }
            
            let m3uContent = '#EXTM3U\n';
            
            currentChannels.forEach(channel => {
                m3uContent += `#EXTINF:-1 tvg-id="${channel.id}" tvg-name="${channel.name}" tvg-logo="${channel.logo_url}" group-title="${channel.category}",${channel.name}\n`;
                m3uContent += `${channel.stream_url}\n`;
            });
            
            // Download as file
            const blob = new Blob([m3uContent], { type: 'text/plain' });
            const url = URL.createObjectURL(blob);
            const a = document.createElement('a');
            a.href = url;
            a.download = `iptv_playlist_${new Date().toISOString().split('T')[0]}.m3u`;
            document.body.appendChild(a);
            a.click();
            document.body.removeChild(a);
            URL.revokeObjectURL(url);
            
            showAlert(`Playlist berhasil diexport (${currentChannels.length} saluran)`, 'success');
        }

        // Update database info
        async function updateDbInfo() {
            try {
                const response = await fetch('iptv_panel.db', { method: 'HEAD' });
                const size = response.headers.get('content-length') || 0;
                const sizeKB = Math.round(size / 1024);
                document.getElementById('dbSize').textContent = `${sizeKB} KB`;
            } catch (error) {
                console.error('Error getting DB size:', error);
            }
        }

        // Backup database
        function backupDatabase() {
            const now = new Date();
            const timestamp = now.toISOString().replace(/[:.]/g, '-');
            const backupName = `iptv_backup_${timestamp}.db`;
            
            // Create download link
            const a = document.createElement('a');
            a.href = 'iptv_panel.db';
            a.download = backupName;
            document.body.appendChild(a);
            a.click();
            document.body.removeChild(a);
            
            showAlert(`Database berhasil di-backup sebagai ${backupName}`, 'success');
        }

        // Reset database
        async function resetDatabase() {
            try {
                const response = await fetch('?action=reset_db');
                const result = await response.json();
                
                if (result.success) {
                    showAlert('Database berhasil direset', 'success');
                    setTimeout(() => {
                        window.location.reload();
                    }, 2000);
                }
            } catch (error) {
                console.error('Error resetting database:', error);
            }
        }

        // Logout
        async function logout() {
            try {
                await fetch('?action=logout');
                window.location.reload();
            } catch (error) {
                console.error('Error logging out:', error);
            }
        }

        // Utility function to escape HTML
        function escapeHtml(text) {
            const div = document.createElement('div');
            div.textContent = text;
            return div.innerHTML;
        }
    </script>
</body>
</html>
<?php } ?>
