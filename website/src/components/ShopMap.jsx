import { useEffect, useRef } from 'react';
import L from 'leaflet';

const DEFAULT_CENTER = [7.4863, 80.3647]; // Kurunegala, Sri Lanka

export default function ShopMap({ shops = [], onSelectShop }) {
  const containerRef = useRef(null);
  const mapRef = useRef(null);
  const markersLayerRef = useRef(null);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return undefined;

    const map = L.map(containerRef.current, {
      center: DEFAULT_CENTER,
      zoom: 11,
    });

    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap contributors',
    }).addTo(map);

    markersLayerRef.current = L.layerGroup().addTo(map);
    mapRef.current = map;

    return () => {
      map.remove();
      mapRef.current = null;
      markersLayerRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const layer = markersLayerRef.current;
    if (!map || !layer) return;

    layer.clearLayers();

    // Farm headquarters marker
    L.circleMarker(DEFAULT_CENTER, {
      radius: 9,
      color: '#D4AF37',
      fillColor: '#0B3D2E',
      fillOpacity: 0.95,
      weight: 3,
    })
      .bindPopup('<strong>Wimalasooriya Farms HQ</strong><br/>Kurunegala, Sri Lanka')
      .addTo(layer);

    const bounds = [DEFAULT_CENTER];

    shops.forEach((shop) => {
      const lat = Number(shop.latitude);
      const lng = Number(shop.longitude);
      if (!Number.isFinite(lat) || !Number.isFinite(lng)) return;
      bounds.push([lat, lng]);

      const title = shop.shopName || shop.name || 'Customer Shop';
      const marker = L.circleMarker([lat, lng], {
        radius: 8,
        color: '#22C55E',
        fillColor: '#16264C',
        fillOpacity: 0.9,
        weight: 2.5,
      });

      marker.bindPopup(
        `<div style="min-width:160px">
          <strong>${title}</strong><br/>
          <small>${shop.shopAddress || 'No address'}</small><br/>
          <small>${shop.phone || ''}</small>
        </div>`
      );
      if (onSelectShop) {
        marker.on('click', () => onSelectShop(shop));
      }
      marker.addTo(layer);
    });

    if (bounds.length > 1) {
      map.fitBounds(bounds, { padding: [36, 36], maxZoom: 13 });
    }
  }, [shops, onSelectShop]);

  return (
    <div className="relative rounded-2xl overflow-hidden border border-[#D4AF37]/30">
      <div ref={containerRef} className="w-full h-[380px] z-0" />
    </div>
  );
}
