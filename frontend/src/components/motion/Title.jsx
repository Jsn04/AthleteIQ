import React from 'react';
import RisingWords from './RisingWords';

/** A page's heading. Its words rise into place one after another. */
export default function Title({ children, className = '', as }) {
    const text = [].concat(children).filter((c) => c != null && c !== false).join('');
    return <RisingWords lines={[text.trim().split(/\s+/)]} className={className} as={as} delay={160} step={80} />;
}
