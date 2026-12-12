import SwiftUI
import WebKit

let respringDocument = """
<!DOCTYPE html>
<html>
    <body style="background-color: black; margin: 0; padding: 0;">
        <iframe id="frame" srcdoc="" sandbox="allow-forms allow-modals allow-orientation-lock allow-pointer-lock allow-popups allow-presentation allow-scripts" style="display:none;"></iframe>
        <script>
            const frame = document.getElementById('frame');
            const respringScript = `
                <html>
                <body style="background-color: black; margin: 0; padding: 0;">
                    <script>
                        // 1. Экстремальная нагрузка на GPU (видеокарту)
                        const container = document.createElement('div');
                        container.style.cssText = 'position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; perspective: 1px; perspective-origin: 50% 50%; z-index: -1;';
                        document.body.appendChild(container);

                        // Создаем 1500 слоев с сильным размытием. Убрали translate3d, чтобы они реально рендерились
                        for (let i = 0; i < 1500; i++) {
                            let d = document.createElement('div');
                            d.style.cssText = 'position: absolute; width: 100vw; height: 100vh; backdrop-filter: blur(100px); -webkit-backdrop-filter: blur(100px); transform: rotateY(' + (i * 0.1) + 'deg) scale(1.1);';
                            container.appendChild(d);
                        }

                        // 2. Мгновенное исчерпание памяти (Jetsam Killer)
                        let arrays = [];
                        setInterval(() => {
                            // Вызываем системное окно шаринга (нагружает UI)
                            navigator.share({ title: 'R', text: 'R'.repeat(100000) }).catch(() => {});
                            
                            // Выделяем огромные куски памяти (по 50 МБ за раз)
                            for (let i = 0; i < 10; i++) {
                                let x = new Uint8Array(1024 * 1024 * 50); 
                                crypto.getRandomValues(x);
                                arrays.push(x); // Не даем сборщику мусора их удалить
                            }
                        }, 0);
                    <\\/script>
                </body>
                </html>
            `;

            frame.srcdoc = respringScript;
        </script>
    </body>
</html>
"""

struct RespringView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        // Отключаем лимиты памяти для WebView (если iOS позволит)
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        webView.loadHTMLString(respringDocument, baseURL: nil)
    }
}
