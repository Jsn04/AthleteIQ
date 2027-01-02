import React from 'react';
import RisingWords from './RisingWords';

/** A page's heading. Its words rise into place one after another. */
export default function Title({ children, className = '', as }) {
    const text = [].concat(children).filter((c) => c != null && c !== false).join('');
    // One size for every page's heading, so only the room around it is its own.
    const room = className.split(/\s+/).filter((c) => !/^(\w+:)?(text-(\d?xl|lg|base|sm)|font-|tracking-|leading-)/.test(c)).join(' ');
    return <RisingWords lines={[text.trim().split(/\s+/)]} className={`t-title ${room}`} as={as} delay={160} step={80} />;
}
