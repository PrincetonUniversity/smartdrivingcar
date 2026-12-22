---
layout: default
title: Welcome
permalink: /
---

<section class="podcast-road" id="media" aria-label="Latest SmartDrivingCars podcast">
  <div class="road-sign audio-sign">
    <h2>
      <a href="https://open.spotify.com/show/673vWwoAqCaXOaelF8QwYr">
        <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <path d="M3 16v-4a9 9 0 0 1 18 0v4"/>
          <rect x="3" y="12" width="5" height="9" rx="2"/>
          <rect x="16" y="12" width="5" height="9" rx="2"/>
        </svg>
        Podcast Audio
      </a>
    </h2>
    <iframe src="https://open.spotify.com/embed/show/673vWwoAqCaXOaelF8QwYr" title="Latest SmartDrivingCars podcast audio on Spotify" allow="autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture" allowfullscreen></iframe>
  </div>
  <div class="road-sign video-sign">
    <h2>
      <a href="https://www.youtube.com/playlist?list=PLFwuZ9jMeu5uwfTZP00zHjP7eSpG34Hsm">
        <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <rect x="2" y="5" width="20" height="14" rx="3"/>
          <path d="M10 8.5v7l6-3.5z" fill="currentColor" stroke="none"/>
        </svg>
        Podcast Video
      </a>
    </h2>
    <iframe src="https://www.youtube.com/embed/videoseries?list=PLFwuZ9jMeu5uwfTZP00zHjP7eSpG34Hsm" title="Latest SmartDrivingCars podcast video on YouTube" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen" allowfullscreen></iframe>
  </div>
</section>

<section class="road-map" aria-label="Explore SmartDrivingCars">
  <div>
    <h2><a href="https://summit.princeton.edu">SmartDrivingCars Summit</a></h2>
    <p>Princeton University</p>
  </div>
  <div>
    <h2><a href="{{ '/newsletter/' | relative_url }}">Newsletter</a></h2>
    <p>By Professor Alain Kornhauser</p>
  </div>
</section>

<section id="assistant" aria-label="Voice assistants">
  <svg class="voice-shapes" viewBox="0 0 280 140" aria-hidden="true" focusable="false">
    <g>
      <path fill="#f57c32" d="M9 57a17 17 0 0 1 17-17h51a17 17 0 0 1 17 17v30a17 17 0 0 1-17 17H50l-21 17v-17h-3A17 17 0 0 1 9 87Z"/>
      <circle cx="32" cy="72" r="5" fill="#183d35"/>
      <circle cx="51" cy="72" r="5" fill="#183d35"/>
      <circle cx="70" cy="72" r="5" fill="#183d35"/>
    </g>
    <g>
      <circle cx="141" cy="72" r="56" fill="#075542" stroke="white" stroke-width="5"/>
      <path d="M111 67v10m15-23v36m15-46v56m15-41v26m15-18v10" stroke="#fff9e8" stroke-width="7" stroke-linecap="round"/>
    </g>
    <g>
      <rect x="201" y="40" width="68" height="68" rx="13" transform="rotate(45 235 74)" fill="#ffbf3d" stroke="white" stroke-width="5"/>
      <g fill="none" stroke="#183d35" stroke-width="4" stroke-linecap="round">
        <rect x="228" y="53" width="14" height="26" rx="7"/>
        <path d="M221 72a14 14 0 0 0 28 0m-14 14v8m-7 0h14"/>
      </g>
    </g>
  </svg>
  <p>Say, <strong>"Play the SmartDrivingCars podcast!"</strong> to your favorite assistant.</p>
</section>

<script>
(() => {
  const shapes = document.querySelector('.voice-shapes');
  const seen = 'sdc-voice-shapes';
  if (!('IntersectionObserver' in window) || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  // Wait for the illustration to enter view. Keep it static if storage is unavailable.
  try {
    if (localStorage.getItem(seen)) return;
  } catch { return; }
  const observer = new IntersectionObserver(([entry]) => {
    if (entry.intersectionRatio < 0.5) return;
    observer.disconnect();
    shapes.classList.remove('waiting');
    try {
      if (localStorage.getItem(seen)) return;
      localStorage.setItem(seen, '1');
      shapes.classList.add('pop');
    } catch { /* The drawing remains visible without storage. */ }
  }, { threshold: 0.5 });
  observer.observe(shapes);
  shapes.classList.add('waiting');
})();
</script>

<section id="books" aria-labelledby="books-title" tabindex="-1">
  <h2 id="books-title">Books by Alain L. Kornhauser and Michael L. Sena</h2>
  <div class="book-list">
    <a href="https://www.amazon.com/dp/B0CT8HZL4K">
      <span class="book-year">Published in 2024</span>
      <h3>The Real Case for Driverless Mobility</h3>
      <p>Putting Driverless Vehicles to Use for Those Who Really Need a Ride</p>
      <span class="book-link">View on Amazon <span aria-hidden="true">↗</span></span>
    </a>
    <a href="https://www.amazon.com/dp/9819826802">
      <span class="book-year">Coming in 2027</span>
      <h3>Driverless Vehicles</h3>
      <p>Enabling Mobility to Work for Riders</p>
      <span class="book-link">View on Amazon <span aria-hidden="true">↗</span></span>
    </a>
  </div>
</section>

<section id="subscribe" aria-labelledby="subscribe-title">
  <img src="{{ '/assets/img/alain-kornhauser.jpeg' | relative_url }}" alt="Professor Alain Kornhauser" width="120" height="120" />
  <div>
    <h2 id="subscribe-title">SmartDrivingCars Newsletter</h2>
    <p>By Professor Alain Kornhauser</p>
  </div>
  <div class="subscription-links">
    <a href="{{ '/subscribe/' | relative_url }}">Subscribe to the Newsletter</a>
    <a href="https://kornhauser.princeton.edu/newsletter">Manage Subscription</a>
  </div>
</section>
